import 'dart:async';

import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_link.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_transport.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _frames(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  late ApeironGame host;
  late ApeironGame guest;
  var ended = false;

  Future<void> start(WidgetTester tester) async {
    final (a, b) = LoopbackTransport.pair();
    ended = false;
    host = ApeironGame(
      seed: 7,
      attackPower: 999,
      coop: CoopLink(role: CoopRole.host, transport: a),
    );
    guest = ApeironGame(
      seed: 7,
      attackPower: 999,
      coop: CoopLink(role: CoopRole.guest, transport: b),
      onCoopEnd: ({required victory}) => ended = true,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            Expanded(child: GameWidget(game: host)),
            Expanded(child: GameWidget(game: guest)),
          ],
        ),
      ),
    );
    await _frames(tester, 6);
  }

  testWidgets('guest mirrors the host room and enemies', (tester) async {
    await start(tester);
    expect(host.enemies, isNotEmpty);
    expect(guest.enemies.length, host.enemies.length);
    expect(
      guest.enemies.map((e) => e.netId).toSet(),
      host.enemies.map((e) => e.netId).toSet(),
    );
    expect(host.remote!.visible, isTrue);
    expect(guest.remote!.visible, isTrue);
  });

  testWidgets('guest hits are applied by the host and shared as XP', (
    tester,
  ) async {
    await start(tester);
    final before = guest.xpEarned;
    for (final e in guest.enemies.toList()) {
      e.position.setFrom(guest.player.position);
    }
    guest.attack();
    await _frames(tester, 6);
    expect(host.kills, greaterThan(0));
    expect(guest.xpEarned, greaterThan(before));
    expect(guest.enemies.length, host.enemies.length);
  });

  testWidgets('host clearing the room unlocks the guest doors', (tester) async {
    await start(tester);
    for (final e in host.enemies.toList()) {
      e.position.setFrom(host.player.position);
    }
    host.attack();
    await _frames(tester, 8);
    expect(host.phase, RoomPhase.unlocked);
    expect(guest.phase, RoomPhase.unlocked);
    expect(guest.room.doorsLocked, isFalse);
  });

  testWidgets('either player reaching the exit moves both to the next room', (
    tester,
  ) async {
    await start(tester);
    for (final e in host.enemies.toList()) {
      e.position.setFrom(host.player.position);
    }
    host.attack();
    await _frames(tester, 8);
    guest.player.position.setValues(
      guest.room.exit.center.dx,
      guest.room.exit.center.dy,
    );
    await _frames(tester, 10);
    expect(host.roomIndex, 1);
    expect(guest.roomIndex, 1);
    expect(guest.enemies.length, host.enemies.length);
  });

  testWidgets('guest is told when the host leaves', (tester) async {
    await start(tester);
    unawaited(host.coop!.close());
    await _frames(tester, 3);
    expect(ended, isTrue);
  });
}
