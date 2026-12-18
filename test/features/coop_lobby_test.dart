import 'package:dungeons_of_apeiron/features/multiplayer/data/coop_lobby_repository.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const aria = CoopMember(slot: 0, name: 'Aria', heroClass: 'mage');

  test('a room holds the host and two guests, no more', () async {
    final lobby = LocalCoopLobbyRepository();
    final room = await lobby.createRoom(seed: 42, host: aria);
    expect(room.code.length, 5);

    final b = await lobby.joinRoom(
      room.code.toLowerCase(),
      name: 'Borin',
      heroClass: 'tank',
    );
    expect(b.slot, 1);
    expect(b.room.seed, 42);
    final c = await lobby.joinRoom(
      room.code,
      name: 'Cara',
      heroClass: 'archer',
    );
    expect(c.slot, 2);
    expect(c.room.members.map((m) => m.name), ['Aria', 'Borin', 'Cara']);
    expect(c.room.members[1].heroClass, 'tank');

    expect(
      () => lobby.joinRoom(room.code, name: 'Dorn', heroClass: 'warrior'),
      throwsA(isA<CoopJoinException>()),
    );
    expect(
      () => lobby.joinRoom('NOPE1', name: 'X', heroClass: 'warrior'),
      throwsA(isA<CoopJoinException>()),
    );

    // A guest who leaves before the start frees the place.
    await lobby.leaveRoom(room.code, 1);
    final again = await lobby.joinRoom(
      room.code,
      name: 'Dorn',
      heroClass: 'warrior',
    );
    expect(again.slot, 1);

    final events = <CoopRoomInfo?>[];
    final sub = lobby.watch(room.code).listen(events.add);
    await lobby.start(room.code);
    await Future<void>.delayed(Duration.zero);
    expect(events.last?.started, isTrue);
    await sub.cancel();
    // Nobody joins once the dungeon has begun.
    await lobby.leaveRoom(room.code, 2);
    expect(
      () => lobby.joinRoom(room.code, name: 'Late', heroClass: 'warrior'),
      throwsA(isA<CoopJoinException>()),
    );
  });

  test('a saved session takes back only its own party', () async {
    final lobby = LocalCoopLobbyRepository();
    final room = await lobby.createRoom(seed: 9, host: aria, sessionId: 'c123');
    expect(room.resumed, isTrue);
    expect(room.sessionId, 'c123');
    expect(
      () => lobby.joinRoom(room.code, name: 'Stranger', heroClass: 'mage'),
      throwsA(isA<CoopJoinException>()),
    );
    final back = await lobby.joinRoom(
      room.code,
      name: 'Borin',
      heroClass: 'tank',
      savedSessions: {'c123'},
    );
    expect(back.slot, 1);
  });

  test('transports of the same room are connected', () async {
    final lobby = LocalCoopLobbyRepository();
    final room = await lobby.createRoom(seed: 1, host: aria);
    final host = lobby.transport(room.code, 0, [0, 1]);
    final guest = lobby.transport(room.code, 1, [0, 1]);
    final got = guest.messages.first;
    host.send({'t': 'hello'});
    final m = await got;
    expect(m['t'], 'hello');
    expect(m['_f'], 0);
  });

  group('BundledTransport', () {
    test('a slow link never queues writes behind each other', () async {
      final writes = <Map<String, dynamic>>[];
      var inFlight = 0;
      var maxInFlight = 0;
      late BundledTransport b;
      final a = BundledTransport(
        slot: 0,
        peers: [0, 1],
        writer: (record) async {
          writes.add(record);
          inFlight++;
          maxInFlight = inFlight > maxInFlight ? inFlight : maxInFlight;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          inFlight--;
          b.receive(0, record);
        },
      );
      b = BundledTransport(
        slot: 1,
        peers: [0, 1],
        writer: (record) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          a.receive(1, record);
        },
      );
      final got = <Map<String, dynamic>>[];
      final sub = b.messages.listen(got.add);
      for (var i = 0; i < 50; i++) {
        a.sendState({'x': i});
        if (i % 10 == 0) a.send({'t': 'ev', 'n': i});
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(maxInFlight, 1);
      // 50 updates squeezed into a couple of writes.
      expect(writes.length, lessThan(6));
      final events = [
        for (final m in got)
          if (m['t'] == 'ev') m['n'],
      ];
      expect(events, [0, 10, 20, 30, 40]);
      expect(got.last['x'], 49);
      expect(got.every((m) => m['_f'] == 0), isTrue);
      // Acknowledged events are not sent again.
      a.sendState({'x': 99});
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect((writes.last['q'] as Map).isEmpty, isTrue);
      await sub.cancel();
    });
  });
}
