import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/progression.dart';
import 'package:dungeons_of_apeiron/game/combat/shop.dart';
import 'package:dungeons_of_apeiron/game/components/pickup.dart';
import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kills every wave of the current room.
Future<void> _clearRoom(WidgetTester tester, ApeironGame game) async {
  for (var i = 0; i < 80 && game.phase == RoomPhase.combat; i++) {
    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    game.player.hp = game.player.maxHp;
    game.attack();
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  sideRoomTests();
  test('levels follow the XP curve', () {
    expect(Progression.levelForXp(0), 1);
    expect(Progression.levelForXp(39), 1);
    expect(Progression.levelForXp(40), 2);
    expect(Progression.levelForXp(120), 3);
    expect(Progression.xpForLevel(4), 240);
  });

  test('loot is deterministic and bosses always drop gold', () {
    final a = LootTable.roll(SeededRandom(5), boss: false);
    final b = LootTable.roll(SeededRandom(5), boss: false);
    expect(a?.kind, b?.kind);
    expect(a?.amount, b?.amount);
    final boss = LootTable.roll(SeededRandom(1), boss: true, room: 4);
    expect(boss?.kind, LootKind.gold);
  });

  test('a boss is chosen for every fifth room, cycling through four', () {
    expect(bossForRoom(4).id, 'boss_warden');
    expect(bossForRoom(9).id, 'boss_widow');
    expect(bossForRoom(19).id, 'boss_drake');
  });

  testWidgets('clearing a room and walking out loads the next one', (
    tester,
  ) async {
    final game = ApeironGame(attackPower: 999);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();

    await _clearRoom(tester, game);
    expect(game.phase, RoomPhase.unlocked);
    expect(game.roomIndex, 0);

    game.player.position.setValues(
      game.room.exit.center.dx,
      game.room.exit.center.dy,
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.roomIndex, 1);
    // Regression: new rooms used to count as cleared on arrival, which
    // opened the doors and froze every enemy.
    expect(game.phase, RoomPhase.combat);
    expect(game.room.doorsLocked, isTrue);
    expect(game.enemies, isNotEmpty);
    expect(game.blueprint.index, 1);
    expect(game.xpEarned, greaterThan(0));
  });

  testWidgets('the fifth room spawns a boss', (tester) async {
    final game = ApeironGame();
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();
    game.roomIndex = 3;
    game.phase = RoomPhase.unlocked;
    game.player.position.setValues(
      game.room.exit.center.dx,
      game.room.exit.center.dy,
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.roomIndex, 4);
    expect(game.enemies.any((e) => e.isBoss), isTrue);
  });
}

void sideRoomTests() {
  testWidgets('side room portal, shrine blessing and merchant purchase', (
    tester,
  ) async {
    // Find a seed whose first optional room is a shrine / any optional room.
    final game = ApeironGame(attackPower: 999, seed: 3);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();

    game.gold = 100;
    final before = game.player.attackPower;
    expect(game.buy(kShopItems[2]), isTrue); // whetstone
    expect(game.player.attackPower, before + 3);
    expect(game.gold, 40);
    expect(game.buy(kShopItems[2]), isFalse);

    game.collect(const LootDrop(LootKind.blessing, 3));
    expect(game.player.attackPower, before + 6);
  });

  test('feature spots are reachable and off the door corridor', () {
    const gen = DungeonGenerator();
    for (final room in gen.generate(2).rooms) {
      for (final bp in [room.blueprint, ?room.optional]) {
        final reach = bp.reachableFloor();
        final spot = bp.featureSpot();
        expect(reach.contains(spot), isTrue);
        expect(bp.isSolid(spot.x, spot.y), isFalse);
      }
    }
  });

  testWidgets('portal leads into the side room and back to the next room', (
    tester,
  ) async {
    var seed = 1;
    late ApeironGame game;
    // Pick a seed where room 1..3 has an optional room.
    for (; seed < 50; seed++) {
      final p = const DungeonGenerator().generate(seed);
      if (p.rooms[0].optional != null) break;
    }
    game = ApeironGame(attackPower: 999, seed: seed);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();
    // Room 0 never has a side room; skip ahead to a room that does.
    final idx = game.plan.rooms.indexWhere((r) => r.optional != null);
    expect(idx, greaterThan(0));
    game.roomIndex = idx - 1;
    game.player.position.setValues(
      game.room.exit.center.dx,
      game.room.exit.center.dy,
    );
    game.phase = RoomPhase.unlocked;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.roomIndex, idx);

    await _clearRoom(tester, game);
    expect(game.phase, RoomPhase.unlocked);

    await tester.pump(const Duration(milliseconds: 16));
    final portal = game.world.children.whereType<Trigger>().single;
    game.player.position.setFrom(portal.position);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.inSideRoom, isTrue);
    expect(game.blueprint.purpose, game.plan.rooms[idx].optional!.purpose);

    // Finish the side room, leave: next main room.
    await _clearRoom(tester, game);
    game.player.position.setValues(
      game.room.exit.center.dx,
      game.room.exit.center.dy,
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.inSideRoom, isFalse);
    expect(game.roomIndex, idx + 1);
  });
}
