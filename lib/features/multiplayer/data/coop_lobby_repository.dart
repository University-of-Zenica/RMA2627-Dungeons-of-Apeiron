import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/coop/coop_transport.dart';

/// A co-op room as seen by the lobby.
class CoopRoomInfo {
  const CoopRoomInfo({
    required this.code,
    required this.seed,
    required this.hostName,
    this.guestName,
    this.started = false,
  });

  final String code;
  final int seed;
  final String hostName;
  final String? guestName;
  final bool started;

  CoopRoomInfo copyWith({String? guestName, bool? started}) => CoopRoomInfo(
    code: code,
    seed: seed,
    hostName: hostName,
    guestName: guestName ?? this.guestName,
    started: started ?? this.started,
  );
}

/// Arguments handed to the game screen when a co-op run starts.
class CoopSessionArgs {
  const CoopSessionArgs({
    required this.code,
    required this.role,
    required this.seed,
  });

  final String code;
  final CoopRole role;
  final int seed;
}

abstract class CoopLobbyRepository {
  /// Creates a room (the creator is the host) and returns it with its code.
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required String hostName,
  });

  /// Joins as guest; null when the code is unknown or the room is taken.
  Future<CoopRoomInfo?> joinRoom(String code, String guestName);

  Stream<CoopRoomInfo?> watch(String code);

  Future<void> start(String code);

  CoopTransport transport(String code, CoopRole role);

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

/// Local development mode: rooms live in this process only, so it can pair
/// two games inside one app instance (tests) but not two devices.
class LocalCoopLobbyRepository implements CoopLobbyRepository {
  final _rooms = <String, CoopRoomInfo>{};
  final _streams = <String, StreamController<CoopRoomInfo?>>{};
  final _pairs = <String, (LoopbackTransport, LoopbackTransport)>{};

  StreamController<CoopRoomInfo?> _ctl(String code) =>
      _streams.putIfAbsent(code, StreamController<CoopRoomInfo?>.broadcast);

  void _publish(CoopRoomInfo info) {
    _rooms[info.code] = info;
    _ctl(info.code).add(info);
  }

  @override
  Future<CoopRoomInfo> createRoom({
    required int seed,
    required String hostName,
  }) async {
    final info = CoopRoomInfo(
      code: generateRoomCode(),
      seed: seed,
      hostName: hostName,
    );
    _publish(info);
    return info;
  }

  @override
  Future<CoopRoomInfo?> joinRoom(String code, String guestName) async {
    final room = _rooms[code.toUpperCase()];
    if (room == null || room.guestName != null) return null;
    final joined = room.copyWith(guestName: guestName);
    _publish(joined);
    return joined;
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
  CoopTransport transport(String code, CoopRole role) {
    final pair = _pairs.putIfAbsent(code, LoopbackTransport.pair);
    return role == CoopRole.host ? pair.$1 : pair.$2;
  }

  @override
  Future<void> closeRoom(String code) async {
    _rooms.remove(code);
    _pairs.remove(code);
    await _streams.remove(code)?.close();
  }
}

final coopLobbyProvider = Provider<CoopLobbyRepository>(
  (ref) => LocalCoopLobbyRepository(),
);
