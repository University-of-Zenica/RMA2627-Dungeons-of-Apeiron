import 'package:dungeons_of_apeiron/features/multiplayer/data/coop_lobby_repository.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_transport.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'host creates a room, guest joins by code, only one guest fits',
    () async {
      final lobby = LocalCoopLobbyRepository();
      final room = await lobby.createRoom(seed: 42, hostName: 'Aria');
      expect(room.code.length, 5);

      final joined = await lobby.joinRoom(room.code.toLowerCase(), 'Borin');
      expect(joined?.seed, 42);
      expect(joined?.guestName, 'Borin');
      expect(await lobby.joinRoom(room.code, 'Third'), isNull);
      expect(await lobby.joinRoom('NOPE1', 'X'), isNull);

      final events = <CoopRoomInfo?>[];
      final sub = lobby.watch(room.code).listen(events.add);
      await lobby.start(room.code);
      await Future<void>.delayed(Duration.zero);
      expect(events.last?.started, isTrue);
      await sub.cancel();
    },
  );

  test('transports of the same room are connected', () async {
    final lobby = LocalCoopLobbyRepository();
    final room = await lobby.createRoom(seed: 1, hostName: 'A');
    final host = lobby.transport(room.code, CoopRole.host);
    final guest = lobby.transport(room.code, CoopRole.guest);
    final got = guest.messages.first;
    host.send({'t': 'hello'});
    expect((await got)['t'], 'hello');
  });
}
