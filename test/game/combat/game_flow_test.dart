import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('killing every enemy clears the room and opens the doors', (
    tester,
  ) async {
    final game = ApeironGame(attackPower: 999);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();

    expect(game.enemies, isNotEmpty);
    expect(game.room.doorsLocked, isTrue);
    expect(game.phase, RoomPhase.combat);

    // Teleport enemies next to the player and swing.
    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    game.attack();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.enemies, isEmpty);
    expect(game.phase, RoomPhase.unlocked);
    expect(game.room.doorsLocked, isFalse);
    expect(game.kills, greaterThan(0));
  });

  testWidgets('enemies hurt the player and death fires the callback', (
    tester,
  ) async {
    var died = false;
    final game = ApeironGame(maxHp: 5, defense: 0, onDeath: () => died = true);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();

    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    for (var i = 0; i < 30 && !died; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(died, isTrue);
    expect(game.player.isDead, isTrue);
  });
}
