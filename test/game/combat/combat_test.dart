import 'package:dungeons_of_apeiron/game/combat/enemy_types.dart';
import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/world/test_room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('eight enemy types over four behaviours', () {
    expect(kEnemyTypes.length, 8);
    expect(
      kEnemyTypes.map((e) => e.behavior).toSet(),
      EnemyBehavior.values.toSet(),
    );
    expect(kEnemyTypes.map((e) => e.id).toSet().length, 8);
  });

  test('damage is reduced by defence but never below 1', () {
    expect(CombatMath.damageAfterDefense(10, 4), 8);
    expect(CombatMath.damageAfterDefense(2, 40), 1);
  });

  test('difficulty scales enemy stats', () {
    expect(CombatMath.scale(20, 1), 20);
    expect(CombatMath.scale(20, 1.5), 30);
  });

  test('deeper rooms unlock more enemy types, early rooms only 3', () {
    final early = {for (var r = 0; r < 8; r++) CombatMath.pickType(0, 0, r).id};
    expect(early.length, lessThanOrEqualTo(3));
    final late = {for (var r = 0; r < 8; r++) CombatMath.pickType(20, 0, r).id};
    expect(late.length, 8);
  });

  test('doors are opaque until unlocked', () {
    final bp = const DungeonGenerator().generate(1).rooms.first.blueprint;
    final room = TestRoom.fromBlueprint(bp);
    expect(room.doors, isNotEmpty);
    expect(room.doorsLocked, isTrue);
    final door = room.doors.first;
    expect(room.hitsWall(door.center, 11), isTrue);
    room.unlockDoors();
    expect(room.doorsLocked, isFalse);
    expect(room.hitsWall(door.center, 11), isFalse);
  });
}
