import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';

import '../../../game/coop/coop_transport.dart';
import 'coop_lobby_repository.dart';

Map<String, dynamic>? _plain(Object? value) {
  if (value == null) return null;
  return jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
}

/// Firebase Realtime Database lobby: `coop/{code}` holds the room, plus
/// `hostState` / `guestState` (latest value) and `hostEvents` / `guestEvents`
/// (ordered queues, removed once read).
class RealtimeCoopLobby implements CoopLobbyRepository {
  RealtimeCoopLobby([FirebaseDatabase? db])
    : _db = db ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  DatabaseReference _room(String code) => _db.ref('coop/$code');

  CoopRoomInfo? _info(String code, Object? value) {
    final m = _plain(value);
    if (m == null || m['seed'] == null) return null;
    return CoopRoomInfo(
      code: code,
      seed: m['seed'] as int,
      hostName: m['host'] as String? ?? 'Host',
      guestName: m['guest'] as String?,
      started: m['started'] == true,
    );
  }

  @override
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required String hostName,
  }) async {
    final code = generateRoomCode();
    await _room(code).set({'seed': seed, 'host': hostName, 'started': false});
    return CoopRoomInfo(code: code, seed: seed, hostName: hostName);
  }

  @override
  Future<CoopRoomInfo?> joinRoom(String code, String guestName) async {
    code = code.trim().toUpperCase();
    final snap = await _room(code).get();
    final info = _info(code, snap.value);
    if (info == null || info.guestName != null) return null;
    await _room(code).child('guest').set(guestName);
    return info.copyWith(guestName: guestName);
  }

  @override
  Stream<CoopRoomInfo?> watch(String code) =>
      _room(code).onValue.map((e) => _info(code, e.snapshot.value));

  @override
  Future<void> start(String code) => _room(code).child('started').set(true);

  @override
  CoopTransport transport(String code, CoopRole role) =>
      _RealtimeTransport(_room(code), role);

  @override
  Future<void> closeRoom(String code) => _room(code).remove();
}

class _RealtimeTransport implements CoopTransport {
  _RealtimeTransport(this._room, this._role) {
    final other = _role == CoopRole.host ? 'guest' : 'host';
    _subs.add(
      _room.child('${other}State').onValue.listen((e) {
        final m = _plain(e.snapshot.value);
        if (m != null) _in.add(m);
      }),
    );
    _subs.add(
      _room.child('${other}Events').onChildAdded.listen((e) {
        final m = _plain(e.snapshot.value);
        if (m != null) _in.add(m);
        e.snapshot.ref.remove();
      }),
    );
  }

  final DatabaseReference _room;
  final CoopRole _role;
  final _in = StreamController<Map<String, dynamic>>();
  final _subs = <StreamSubscription<Object?>>[];
  Future<void> _lastSend = Future.value();

  String get _me => _role == CoopRole.host ? 'host' : 'guest';

  @override
  Stream<Map<String, dynamic>> get messages => _in.stream;

  @override
  void send(Map<String, dynamic> message) {
    _lastSend = _room.child('${_me}Events').push().set(message);
  }

  @override
  void sendState(Map<String, dynamic> message) {
    _lastSend = _room.child('${_me}State').set(message);
  }

  @override
  Future<void> close() async {
    try {
      await _lastSend;
    } catch (_) {}
    for (final s in _subs) {
      await s.cancel();
    }
    await _in.close();
  }
}
