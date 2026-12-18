import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/coop/coop_transport.dart';

/// A player in a co-op room. Slot 0 is the host.
class CoopMember {
  const CoopMember({
    required this.slot,
    required this.name,
    this.heroClass = 'warrior',
  });

  final int slot;
  final String name;

  /// Hero class name (`warrior`, `mage`...).
  final String heroClass;

  Map<String, dynamic> toMap() => {'n': name, 'c': heroClass};

  static CoopMember fromMap(int slot, Object? map) => CoopMember(
    slot: slot,
    name: map is Map ? '${map['n'] ?? 'Hero'}' : 'Hero',
    heroClass: map is Map ? '${map['c'] ?? 'warrior'}' : 'warrior',
  );
}

/// A co-op room as seen by the lobby.
class CoopRoomInfo {
  const CoopRoomInfo({
    required this.code,
    required this.seed,
    required this.sessionId,
    required this.members,
    this.resumed = false,
    this.started = false,
  });

  final String code;
  final int seed;

  /// Id the party's saves are stored under.
  final String sessionId;

  /// Continues a saved session: only its party may join.
  final bool resumed;

  /// Everyone in the room, ordered by slot.
  final List<CoopMember> members;
  final bool started;

  String get hostName => members.firstOrNull?.name ?? 'Host';
  List<CoopMember> get guests => [
    for (final m in members)
      if (m.slot != 0) m,
  ];
  bool get isFull => members.length >= kMaxCoopPlayers;

  CoopRoomInfo copyWith({List<CoopMember>? members, bool? started}) =>
      CoopRoomInfo(
        code: code,
        seed: seed,
        sessionId: sessionId,
        resumed: resumed,
        members: members ?? this.members,
        started: started ?? this.started,
      );

  /// Why a hero holding [savedSessions] may not join, or null if they may.
  String? refusalFor(Set<String> savedSessions) {
    if (started) return 'That dungeon has already begun.';
    if (isFull) return 'That room is full ($kMaxCoopPlayers players).';
    if (resumed && !savedSessions.contains(sessionId)) {
      return 'This is a saved session. Only its original party can join.';
    }
    return null;
  }
}

class CoopJoinException implements Exception {
  CoopJoinException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Arguments handed to the game screen when a co-op run starts.
class CoopSessionArgs {
  const CoopSessionArgs({
    required this.code,
    required this.slot,
    required this.seed,
    required this.sessionId,
    required this.members,
  });

  final String code;
  final int slot;
  final int seed;
  final String sessionId;
  final List<CoopMember> members;

  CoopRole get role => roleOf(slot);
  int get partySize => members.length;

  /// Names of the other players.
  List<String> get partners => [
    for (final m in members)
      if (m.slot != slot) m.name,
  ];
}

abstract class CoopLobbyRepository {
  /// Creates a room (the creator is the host) and returns it with its code.
  /// Pass [sessionId] to continue a saved session.
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required CoopMember host,
    String? sessionId,
  });

  /// Joins as a guest and returns the room and the slot given. Throws
  /// [CoopJoinException] when the code is unknown, the room is full or has
  /// begun, or it is a saved session this hero was not part of.
  Future<({CoopRoomInfo room, int slot})> joinRoom(
    String code, {
    required String name,
    required String heroClass,
    Set<String> savedSessions = const {},
  });

  /// A guest leaves before the start.
  Future<void> leaveRoom(String code, int slot);

  Stream<CoopRoomInfo?> watch(String code);

  Future<void> start(String code);

  /// Connection of the player in [slot] to the others in [peers].
  CoopTransport transport(String code, int slot, Iterable<int> peers);

  Future<void> closeRoom(String code);
}

const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Lobby codes are not part of dungeon generation, so plain [Random] is fine.
String generateRoomCode([Random? random]) {
  final r = random ?? Random();
  return List.generate(
    5,
    (_) => _codeAlphabet[r.nextInt(_codeAlphabet.length)],
  ).join();
}

/// Id of a new co-op session (saves of the whole party share it).
String newSessionId([Random? random]) =>
    'c${DateTime.now().millisecondsSinceEpoch}${generateRoomCode(random)}';

/// Local development mode: rooms live in this process only, so it can pair
/// games inside one app instance (tests) but not separate devices.
class LocalCoopLobbyRepository implements CoopLobbyRepository {
  final _rooms = <String, CoopRoomInfo>{};
  final _streams = <String, StreamController<CoopRoomInfo?>>{};
  final _groups = <String, List<LoopbackTransport>>{};

  StreamController<CoopRoomInfo?> _ctl(String code) =>
      _streams.putIfAbsent(code, StreamController<CoopRoomInfo?>.broadcast);

  void _publish(CoopRoomInfo info) {
    _rooms[info.code] = info;
    _ctl(info.code).add(info);
  }

  @override
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required CoopMember host,
    String? sessionId,
  }) async {
    final info = CoopRoomInfo(
      code: generateRoomCode(),
      seed: seed,
      sessionId: sessionId ?? newSessionId(),
      resumed: sessionId != null,
      members: [
        CoopMember(slot: 0, name: host.name, heroClass: host.heroClass),
      ],
    );
    _publish(info);
    return info;
  }

  @override
  Future<({CoopRoomInfo room, int slot})> joinRoom(
    String code, {
    required String name,
    required String heroClass,
    Set<String> savedSessions = const {},
  }) async {
    final room = _rooms[code.trim().toUpperCase()];
    if (room == null) throw CoopJoinException('No room with that code.');
    final refusal = room.refusalFor(savedSessions);
    if (refusal != null) throw CoopJoinException(refusal);
    final taken = {for (final m in room.members) m.slot};
    final slot = [1, 2].firstWhere((s) => !taken.contains(s));
    final joined = room.copyWith(
      members: [
        ...room.members,
        CoopMember(slot: slot, name: name, heroClass: heroClass),
      ]..sort((a, b) => a.slot.compareTo(b.slot)),
    );
    _publish(joined);
    return (room: joined, slot: slot);
  }

  @override
  Future<void> leaveRoom(String code, int slot) async {
    final room = _rooms[code];
    if (room == null) return;
    _publish(
      room.copyWith(
        members: [
          for (final m in room.members)
            if (m.slot != slot) m,
        ],
      ),
    );
  }

  @override
  Stream<CoopRoomInfo?> watch(String code) async* {
    final current = _rooms[code];
    if (current != null) yield current;
    yield* _ctl(code).stream;
  }

  @override
  Future<void> start(String code) async {
    final room = _rooms[code];
    if (room != null) _publish(room.copyWith(started: true));
  }

  @override
  CoopTransport transport(String code, int slot, Iterable<int> peers) => _groups
      .putIfAbsent(code, () => LoopbackTransport.group(kMaxCoopPlayers))[slot];

  @override
  Future<void> closeRoom(String code) async {
    _rooms.remove(code);
    _groups.remove(code);
    await _streams.remove(code)?.close();
  }
}

final coopLobbyProvider = Provider<CoopLobbyRepository>(
  (ref) => LocalCoopLobbyRepository(),
);

/// Why the co-op lobby was opened: to join a code straight away, or to host
/// a room and invite guild mates or call the guild to arms.
class CoopLobbyIntent {
  const CoopLobbyIntent({
    this.joinCode,
    this.inviteUids = const [],
    this.callToArms = false,
  });

  final String? joinCode;

  /// Guild members (by account id) to invite once the room is up.
  final List<String> inviteUids;
  final bool callToArms;
}
