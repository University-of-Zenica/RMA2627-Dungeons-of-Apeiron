import 'package:dungeons_of_apeiron/game/combat/bosses.dart';
import 'package:dungeons_of_apeiron/game/combat/enemy_types.dart';
import 'package:dungeons_of_apeiron/game/components/boss.dart';
import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/world/test_room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('30 enemy types cover every behaviour', () {
    expect(kEnemyTypes.length, 30);
    expect(
      kEnemyTypes.map((e) => e.behavior).toSet(),
      EnemyBehavior.values.toSet(),
    );
    for (final e in kEnemyTypes) {
      if (e.minion.isNotEmpty) expect(enemyTypeById(e.minion).id, e.minion);
    }
  });

  test('10 bosses and 5 superbosses, all ids unique, all with moves', () {
    expect(kBossTypes.length, 10);
    expect(kSuperBossTypes.length, 5);
    final all = [
      ...kEnemyTypes,
      ...kMinionTypes,
      ...kBossTypes,
      ...kSuperBossTypes,
    ];
    expect(all.map((e) => e.id).toSet().length, all.length);
    for (final b in [...kBossTypes, ...kSuperBossTypes]) {
      expect(kBossMoves[b.id], isNotNull, reason: b.id);
    }
  });

  test('every superboss is met by room 250 and no boss repeats in a row', () {
    for (final seed in [1, 2, 99]) {
      final supers = {
        for (var i = 49; i < 250; i += 50) bossForRoom(seed, i).id,
      };
      expect(supers, kSuperBossTypes.map((e) => e.id).toSet());
      for (var i = 9; i < 240; i += 10) {
        expect(
          bossForRoom(seed, i).id,
          isNot(bossForRoom(seed, i + 10).id),
          reason: 'seed $seed room $i',
        );
      }
    }
  });

  test('damage is reduced by defence but never below 1', () {
    expect(CombatMath.damageAfterDefense(10, 4), 8);
    expect(CombatMath.damageAfterDefense(2, 40), 1);
  });

  test('difficulty scales enemy stats', () {
    expect(CombatMath.scale(20, 1), 20);
    expect(CombatMath.scale(20, 1.5), 30);
  });

  test('deep monsters stay out of the first rooms; all appear later', () {
    final early = <EnemyType>{}, late = <EnemyType>{};
    for (var seed = 0; seed < 40; seed++) {
      for (var roll = 0; roll < 8; roll++) {
        early.add(EnemyRoster.pick(seed, 0, roll % 4, roll));
        late.add(EnemyRoster.pick(seed, 120 + seed * 10, roll % 4, roll));
      }
    }
    final deepest = kEnemyTypes
        .map((e) => e.depth)
        .reduce((a, b) => a > b ? a : b);
    expect(early.every((e) => e.depth < deepest), isTrue);
    expect(late.length, greaterThan(22));
  });

  test('doors are opaque until unlocked', () {
    final bp = const DungeonGenerator().generate(1).room(0).blueprint;
    final room = TestRoom.fromBlueprint(bp);
    expect(room.doors, isNotEmpty);
    expect(room.doorsLocked, isTrue);
    final door = room.doors.first;
    expect(room.hitsWall(door.center, 11), isTrue);
    room.unlockDoors();
    expect(room.doorsLocked, isFalse);
    expect(room.hitsWall(door.center, 8), isFalse);
  });
}
