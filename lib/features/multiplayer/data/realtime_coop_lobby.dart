import 'dart:async';
import 'dart:convert';

import 'package:firebase_database/firebase_database.dart';

import '../../../game/coop/coop_transport.dart';
import 'coop_lobby_repository.dart';

Map<String, dynamic>? _plain(Object? value) {
  if (value is! Map) return null;
  return jsonDecode(jsonEncode(value)) as Map<String, dynamic>;
}

/// Firebase Realtime Database lobby. `coop/{code}` holds the room: seed,
/// session id, `members/s0..s2` and `live/s0..s2`, one record per player
/// that the [BundledTransport] keeps overwriting.
class RealtimeCoopLobby implements CoopLobbyRepository {
  RealtimeCoopLobby([FirebaseDatabase? db])
    : _db = db ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  DatabaseReference _room(String code) => _db.ref('coop/$code');

  CoopRoomInfo? _info(String code, Object? value) {
    final m = _plain(value);
    if (m == null || m['seed'] == null) return null;
    final members = m['members'];
    return CoopRoomInfo(
      code: code,
      seed: (m['seed'] as num).toInt(),
      sessionId: '${m['sid'] ?? code}',
      resumed: m['resumed'] == true,
      started: m['started'] == true,
      members: [
        for (var slot = 0; slot < kMaxCoopPlayers; slot++)
          if (members is Map && members['s$slot'] != null)
            CoopMember.fromMap(slot, members['s$slot']),
      ],
    );
  }

  @override
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required CoopMember host,
    String? sessionId,
  }) async {
    final code = generateRoomCode();
    final sid = sessionId ?? newSessionId();
    final me = CoopMember(slot: 0, name: host.name, heroClass: host.heroClass);
    await _room(code).set({
      'seed': seed,
      'sid': sid,
      'resumed': sessionId != null,
      'started': false,
      'members': {'s0': me.toMap()},
    });
    return CoopRoomInfo(
      code: code,
      seed: seed,
      sessionId: sid,
      resumed: sessionId != null,
      members: [me],
    );
  }

  @override
  Future<({CoopRoomInfo room, int slot})> joinRoom(
    String code, {
    required String name,
    required String heroClass,
    Set<String> savedSessions = const {},
  }) async {
    code = code.trim().toUpperCase();
    final info = _info(code, (await _room(code).get()).value);
    if (info == null) throw CoopJoinException('No room with that code.');
    final refusal = info.refusalFor(savedSessions);
    if (refusal != null) throw CoopJoinException(refusal);

    // Two guests may join at the same moment: claim a free slot atomically.
    var slot = -1;
    final result = await _room(code)
        .child('members')
        .runTransaction((Object? current) {
          final taken = current is Map ? current : const {};
          slot = -1;
          for (final s in [1, 2]) {
            if (taken['s$s'] == null) {
              slot = s;
              break;
            }
          }
          if (slot < 0) return Transaction.abort();
          return Transaction.success({
            ...taken,
            's$slot': {'n': name, 'c': heroClass},
          });
        });
    if (!result.committed || slot < 0) {
      throw CoopJoinException('That room is full ($kMaxCoopPlayers players).');
    }
    final joined = _info(code, (await _room(code).get()).value) ?? info;
    return (room: joined, slot: slot);
  }

  @override
  Future<void> leaveRoom(String code, int slot) =>
      _room(code).child('members/s$slot').remove();

  @override
  Stream<CoopRoomInfo?> watch(String code) =>
      _room(code).onValue.map((e) => _info(code, e.snapshot.value));

  @override
  Future<void> start(String code) => _room(code).child('started').set(true);

  @override
  CoopTransport transport(String code, int slot, Iterable<int> peers) =>
      _RealtimeTransport(_room(code).child('live'), slot, peers);

  @override
  Future<void> closeRoom(String code) => _room(code).remove();
}

class _RealtimeTransport extends BundledTransport {
  _RealtimeTransport(DatabaseReference live, int slot, Iterable<int> peers)
    : super(
        slot: slot,
        peers: peers,
        writer: (record) => live.child('s$slot').set(record),
      ) {
    void onRecord(DatabaseEvent e) {
      final key = e.snapshot.key ?? '';
      final from = int.tryParse(key.replaceFirst('s', ''));
      final record = _plain(e.snapshot.value);
      if (from == null || record == null) return;
      receive(from, record);
    }

    _subs
      ..add(live.onChildAdded.listen(onRecord))
      ..add(live.onChildChanged.listen(onRecord));
  }

  final _subs = <StreamSubscription<DatabaseEvent>>[];

  @override
  Future<void> close() async {
    await super.close();
    for (final s in _subs) {
      await s.cancel();
    }
  }
}
