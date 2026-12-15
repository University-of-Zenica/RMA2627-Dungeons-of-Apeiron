import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> startGame(WidgetTester tester, ApeironGame game) async {
  await tester.pumpWidget(GameWidget(game: game));
  await tester.pump();
  await tester.pump();
}

void run(ApeironGame game, double seconds) {
  for (var t = 0.0; t < seconds; t += 1 / 30) {
    game.update(1 / 30);
  }
}

/// Sits out an intro, then kills every wave of the current room.
void clearRoom(ApeironGame game) {
  for (var i = 0; i < 600 && game.phase == RoomPhase.combat; i++) {
    if (!game.inScene) {
      for (final e in game.enemies.toList()) {
        game.strike(e, 100000000);
      }
    }
    game.player.hp = game.player.maxHp;
    game.update(1 / 30);
  }
}

/// Walks through the exit; the next room is loaded afterwards.
void leaveRoom(ApeironGame game) {
  final exit = game.room.exit.center;
  game.player.position.setValues(exit.dx, exit.dy);
  game
    ..update(1 / 30)
    ..update(1 / 30);
}

/// Jumps to main room [index] through the exit of the current one.
void jumpTo(ApeironGame game, int index) {
  game
    ..inShop = false
    ..inSideRoom = false
    ..roomIndex = index - 1;
  // Behind a boss there would be the merchant first.
  if (index > 0 && game.plan.room(index - 1).shop != null) game.inShop = true;
  game
    ..phase = RoomPhase.unlocked
    ..room.unlockDoors();
  leaveRoom(game);
}
