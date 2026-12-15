import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/bosses.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:dungeons_of_apeiron/game/components/pickup.dart';
import 'package:dungeons_of_apeiron/game/generation/room_blueprint.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

void main() {
  testWidgets('killing every enemy clears the room and opens the doors', (
    tester,
  ) async {
    final game = ApeironGame(attackPower: 999);
    await startGame(tester, game);
    expect(game.enemies, isNotEmpty);
    expect(game.room.doorsLocked, isTrue);
    expect(game.phase, RoomPhase.combat);

    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    game.attack();
    run(game, 0.2);
    expect(game.kills, greaterThan(0));
    clearRoom(game);
    expect(game.enemies, isEmpty);
    expect(game.phase, RoomPhase.unlocked);
    expect(game.room.doorsLocked, isFalse);
  });

  testWidgets('monsters doze for two seconds unless attacked', (tester) async {
    final game = ApeironGame(maxHp: 100);
    await startGame(tester, game);
    void surround() {
      for (final e in game.enemies.toList()) {
        e.position.setFrom(game.player.position);
      }
    }

    surround();
    expect(game.calm, isTrue);
    run(game, 1.7);
    expect(game.player.hp, 100);
    expect(game.calm, isTrue);
    run(game, 0.5);
    expect(game.calm, isFalse);

    final woken = ApeironGame();
    await startGame(tester, woken);
    expect(woken.calm, isTrue);
    woken.attack();
    expect(woken.calm, isFalse);
  });

  testWidgets('enemies hurt the player and death fires the callback', (
    tester,
  ) async {
    var died = false;
    final game = ApeironGame(maxHp: 5, defense: 0, onDeath: () => died = true);
    await startGame(tester, game);
    for (var i = 0; i < 400 && !died; i++) {
      for (final e in game.enemies.toList()) {
        if (i % 60 == 0) e.position.setFrom(game.player.position);
      }
      game.update(1 / 30);
    }
    expect(died, isTrue);
    expect(game.player.isDead, isTrue);
  });

  testWidgets('room 10: two-second intro, boss, safe exit, shop, room 11', (
    tester,
  ) async {
    final saves = <RunSave>[];
    var shopOpened = 0;
    final game = ApeironGame(
      seed: 4,
      onCheckpoint: saves.add,
      onShop: () => shopOpened++,
    );
    await startGame(tester, game);
    jumpTo(game, 9);
    expect(game.blueprint.purpose, RoomPurpose.boss);
    expect(game.inScene, isTrue);
    final at = game.player.position.clone();
    game
      ..attack()
      ..dodge();
    run(game, 1.6);
    expect(game.inScene, isTrue);
    expect(game.player.hp, game.player.maxHp);
    expect(game.player.position, at);
    run(game, 0.5);
    expect(game.inScene, isFalse);
    expect(game.canLeaveSafely, isFalse);
    expect(game.enemies.single.isBoss, isTrue);

    game.strike(game.enemies.single, 100000000);
    run(game, 0.2);
    expect(game.phase, RoomPhase.unlocked);
    expect(game.canLeaveSafely, isTrue);
    expect(saves.single.room, 9);
    expect(game.aperon, AperonRules.perBoss);

    leaveRoom(game);
    expect(game.inShop, isTrue);
    expect(game.roomIndex, 9);
    expect(game.canLeaveSafely, isTrue);
    final merchant = game.world.children.whereType<Merchant>().single;
    game.player.position.setFrom(merchant.position);
    run(game, 1);
    expect(shopOpened, 1);

    leaveRoom(game);
    expect(game.inShop, isFalse);
    expect(game.roomIndex, 10);
    expect(game.canLeaveSafely, isFalse);
    expect(game.phase, RoomPhase.combat);
    clearRoom(game);
    expect(game.aperon, AperonRules.perBoss + 1);
  });

  testWidgets('room 50 brings a superboss with a five-second intro', (
    tester,
  ) async {
    final game = ApeironGame(seed: 4);
    await startGame(tester, game);
    jumpTo(game, 49);
    run(game, 4.6);
    expect(game.inScene, isTrue);
    run(game, 0.5);
    expect(game.inScene, isFalse);
    expect(kSuperBossTypes, contains(game.enemies.single.type));
    clearRoom(game);
    expect(game.aperon, AperonRules.perSuperBoss + 1);
  });

  testWidgets('a paused run continues in the shop with everything kept', (
    tester,
  ) async {
    const save = RunSave(
      seed: 4,
      room: 19,
      xp: 500,
      gold: 77,
      hp: 33,
      mp: 12,
      kills: 60,
      blessings: 3,
      items: {'heal': 2},
    );
    final game = ApeironGame(seed: 4, resume: RunSave.fromMap(save.toMap()));
    await startGame(tester, game);
    expect(game.inShop, isTrue);
    expect(game.roomIndex, 19);
    expect(game.gold, 77);
    expect(game.player.hp, 33);
    expect(game.level, greaterThan(3));
    expect(game.bag.countOf('heal'), 2);
    expect(game.player.attackPower, 10 + 2 * (game.level - 1) + 3);
    final again = game.snapshot();
    expect(again.toMap(), save.toMap());
    leaveRoom(game);
    expect(game.roomIndex, 20);
    expect(game.aperon, 0, reason: 'old rooms are not paid twice');
  });
}
