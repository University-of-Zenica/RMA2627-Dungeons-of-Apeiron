import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/components/side_stairs.dart';
import 'package:dungeons_of_apeiron/game/combat/progression.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:dungeons_of_apeiron/game/combat/utility_items.dart';
import 'package:dungeons_of_apeiron/game/components/pickup.dart';
import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';
import 'package:dungeons_of_apeiron/game/generation/room_blueprint.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

void main() {
  test('levels follow the XP curve', () {
    expect(Progression.levelForXp(0), 1);
    expect(Progression.levelForXp(39), 1);
    expect(Progression.levelForXp(40), 2);
    expect(Progression.levelForXp(120), 3);
    expect(Progression.xpForLevel(4), 240);
  });

  test('loot is deterministic and only hearts, gold and utility items', () {
    for (var s = 0; s < 300; s++) {
      final a = LootTable.roll(SeededRandom(s), room: 4);
      final b = LootTable.roll(SeededRandom(s), room: 4);
      expect(a?.kind, b?.kind);
      expect(a?.amount, b?.amount);
      expect(a?.item?.id, b?.item?.id);
      expect(a?.kind, isNot(LootKind.blessing));
    }
  });

  test('Aperon starts after room 10', () {
    expect(AperonRules.forRoom(10), 0);
    expect(AperonRules.forRoom(11), 1);
  });

  test('the merchant always sells healing and mana, seven kinds', () {
    for (var seed = 0; seed < 50; seed++) {
      final ids = merchantStock(seed, 9).map((i) => i.id).toSet();
      expect(ids.length, 7);
      expect(ids, containsAll(['heal', 'heal2', 'mana']));
    }
  });

  test('the bag holds six kinds in limited stacks', () {
    final bag = Bag();
    final heal = utilityById('heal')!;
    for (var i = 0; i < heal.stack; i++) {
      expect(bag.add(heal), isTrue);
    }
    expect(bag.add(heal), isFalse);
    for (final i in kUtilityItems.skip(1).take(5)) {
      expect(bag.add(i), isTrue);
    }
    expect(bag.add(kUtilityItems[6]), isFalse);
    expect(bag.take('heal'), isTrue);
    expect(bag.countOf('heal'), heal.stack - 1);
  });

  testWidgets('clearing a room and walking out loads the next one', (
    tester,
  ) async {
    final game = ApeironGame();
    await startGame(tester, game);
    clearRoom(game);
    expect(game.phase, RoomPhase.unlocked);
    leaveRoom(game);
    expect(game.roomIndex, 1);
    // Regression: new rooms used to count as cleared on arrival, which
    // opened the doors and froze every enemy.
    expect(game.phase, RoomPhase.combat);
    expect(game.room.doorsLocked, isTrue);
    expect(game.enemies, isNotEmpty);
    expect(game.blueprint.index, 1);
    expect(game.xpEarned, greaterThan(0));
  });

  testWidgets('buying costs gold; items work and are used up', (tester) async {
    final game = ApeironGame(seed: 3);
    await startGame(tester, game);
    final heal = utilityById('heal')!;
    expect(game.buy(heal), isFalse);
    game.gold = 1000;
    expect(game.buy(heal), isTrue);
    expect(game.gold, 1000 - heal.priceAt(0));

    expect(game.useItem('heal'), isFalse, reason: 'already healthy');
    game.player.hp = 10;
    expect(game.useItem('heal'), isTrue);
    expect(game.player.hp, 40);
    expect(game.bag.countOf('heal'), 0);

    for (final id in ['fury', 'stone', 'smoke', 'frost', 'fire']) {
      game.bag.add(utilityById(id)!);
      expect(game.useItem(id), isTrue, reason: id);
    }
    expect(game.player.fury, closeTo(1.4, 1e-9));
    expect(game.player.barrier, 40);
    expect(game.calm, isTrue);
    game.player.takeDamage(30);
    expect(game.player.hp, 40, reason: 'stoneskin absorbs the hit');

    game.bag.add(utilityById('phoenix')!);
    run(game, 1);
    game.player.takeDamage(100000);
    expect(game.player.isDead, isFalse);
    expect(game.player.hp, 50);
    expect(game.bag.countOf('phoenix'), 0);
  });

  test('feature spots are reachable and off the door corridor', () {
    final plan = const DungeonGenerator().generate(2);
    for (var i = 0; i < 60; i++) {
      final room = plan.room(i);
      for (final bp in [room.blueprint, ?room.optional, ?room.shop]) {
        final reach = bp.reachableFloor();
        final spot = bp.featureSpot();
        expect(reach.contains(spot), isTrue);
        expect(bp.isSolid(spot.x, spot.y), isFalse);
      }
    }
  });

  testWidgets('portal leads into the side room and on to the next room', (
    tester,
  ) async {
    final game = ApeironGame(seed: 1);
    await startGame(tester, game);
    var idx = 1;
    while (game.plan.room(idx).optional == null) {
      idx++;
    }
    jumpTo(game, idx);
    expect(game.roomIndex, idx);
    clearRoom(game);
    run(game, 0.1);
    final portal = game.world.children.whereType<SideStairs>().single;
    game.player.position.setFrom(portal.position);
    // The stairwell takes a moment to grind open.
    run(game, 1);
    expect(game.inSideRoom, isTrue);
    expect(game.blueprint.purpose, game.plan.room(idx).optional!.purpose);

    clearRoom(game);
    leaveRoom(game);
    expect(game.inSideRoom, isFalse);
    expect(game.roomIndex, idx + 1);
  });

  testWidgets('admin skips go room by room, then to the bosses', (
    tester,
  ) async {
    final game = ApeironGame(seed: 1);
    await startGame(tester, game);
    expect(game.roomIndex, 0);
    // Enemies are still alive: the skip does not wait for them.
    game.skipRoom();
    run(game, 0.1);
    expect(game.roomIndex, 1);
    expect(game.phase, RoomPhase.combat);

    expect(game.nextBossRoom, 9);
    game.skipRoom(to: game.nextBossRoom);
    run(game, 0.1);
    expect(game.blueprint.purpose, RoomPurpose.boss);

    expect(game.nextSuperbossRoom, 49);
    game.skipRoom(to: game.nextSuperbossRoom);
    run(game, 0.1);
    expect(game.roomIndex, 49);
    expect(game.blueprint.purpose, RoomPurpose.superboss);
    expect(game.nextSuperbossRoom, 99);
  });

  testWidgets('a dropped item stays on the floor until the hero comes back', (
    tester,
  ) async {
    final game = ApeironGame(seed: 3);
    await startGame(tester, game);
    final item = kUtilityItems.first;
    game.bag.add(item);
    expect(game.dropItem(item.id), isTrue);
    expect(game.bag.countOf(item.id), 0);
    run(game, 0.2);
    final floor = game.world.children.whereType<Pickup>().single;
    // Standing on it does not pick it straight back up.
    game.player.position.setFrom(floor.position);
    run(game, 0.3);
    expect(game.bag.countOf(item.id), 0);
    // Step away and back: taken.
    game.player.position.add(Vector2(60, 0));
    run(game, 0.1);
    game.player.position.setFrom(floor.position);
    run(game, 0.1);
    expect(game.bag.countOf(item.id), 1);
  });
}
