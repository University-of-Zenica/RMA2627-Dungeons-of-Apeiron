import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/components/enemy.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Regression: from the second room on, enemies used to be frozen because the
/// room counted as cleared before they had spawned.
void main() {
  testWidgets('enemies in all 20 rooms are awake and move', (tester) async {
    final game = ApeironGame(
      seed: 5,
      maxHp: 1000000,
      characterClass: CharacterClass.tank,
    );
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    for (var room = 0; room < game.plan.rooms.length; room++) {
      expect(game.roomIndex, room);
      expect(game.phase, RoomPhase.combat, reason: 'room $room');
      final seen = <Enemy, Vector2>{};
      var moved = false;
      for (var i = 0; i < 150 && !moved; i++) {
        game.update(1 / 30);
        for (final e in game.enemies) {
          final from = seen.putIfAbsent(e, () => e.position.clone());
          if (e.position.distanceTo(from) > 10) moved = true;
        }
      }
      expect(moved, isTrue, reason: 'room $room (${game.blueprint.name})');
      for (var i = 0; i < 400 && game.phase == RoomPhase.combat; i++) {
        for (final e in game.enemies.toList()) {
          game.strike(e, 1000000);
        }
        game.update(1 / 30);
      }
      expect(game.phase, RoomPhase.unlocked, reason: 'room $room');
      final exit = game.room.exit.center;
      game.player.position.setValues(exit.dx, exit.dy);
      game.update(1 / 30);
    }
    expect(game.phase, RoomPhase.victory);
  });
}
