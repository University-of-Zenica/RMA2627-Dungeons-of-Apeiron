import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/components/enemy.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

/// Regression: from the second room on, enemies used to be frozen because the
/// room counted as cleared before they had spawned.
void main() {
  testWidgets('60 rooms in a row: enemies wake up, shops follow bosses', (
    tester,
  ) async {
    final game = ApeironGame(
      seed: 5,
      maxHp: 1000000,
      characterClass: CharacterClass.tank,
    );
    await startGame(tester, game);
    for (var room = 0; room < 60; room++) {
      final why = 'room $room (${game.blueprint.name})';
      expect(game.roomIndex, room);
      expect(game.phase, RoomPhase.combat, reason: why);
      final seen = <Enemy, Vector2>{};
      var moved = false;
      for (var i = 0; i < 400 && !moved; i++) {
        game.update(1 / 30);
        for (final e in game.enemies) {
          final from = seen.putIfAbsent(e, () => e.position.clone());
          if (e.position.distanceTo(from) > 10) moved = true;
        }
      }
      expect(moved, isTrue, reason: why);
      clearRoom(game);
      expect(game.phase, RoomPhase.unlocked, reason: why);
      leaveRoom(game);
      expect(game.inShop, room % 10 == 9, reason: why);
      if (game.inShop) leaveRoom(game);
    }
  });
}
