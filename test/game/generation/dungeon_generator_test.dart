import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/generation/room_blueprint.dart';
import 'package:dungeons_of_apeiron/game/generation/room_templates.dart';
import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';
import 'package:flutter_test/flutter_test.dart';

Set<TilePos> _reachable(RoomBlueprint bp, TilePos from) {
  final seen = {from};
  final queue = [from];
  while (queue.isNotEmpty) {
    final p = queue.removeLast();
    for (final d in const [
      TilePos(1, 0),
      TilePos(-1, 0),
      TilePos(0, 1),
      TilePos(0, -1),
    ]) {
      final n = TilePos(p.x + d.x, p.y + d.y);
      if (!bp.isSolid(n.x, n.y) && seen.add(n)) queue.add(n);
    }
  }
  return seen;
}

void main() {
  test('SeededRandom is deterministic', () {
    final a = SeededRandom(42), b = SeededRandom(42);
    expect(
      [for (var i = 0; i < 20; i++) a.nextInt(1000)],
      [for (var i = 0; i < 20; i++) b.nextInt(1000)],
    );
  });

  test('there are 15 well-formed templates', () {
    expect(kRoomTemplates.length, 15);
    for (final t in kRoomTemplates) {
      expect(t.rows.length, RoomTemplate.interiorRows, reason: t.name);
      for (final r in t.rows) {
        expect(r.length, RoomTemplate.interiorCols, reason: t.name);
      }
      if (t.bossSuitable) {
        expect(t.rows.join().contains('B'), isTrue, reason: t.name);
      }
    }
  });

  test('same seed gives identical dungeon, different seed differs', () {
    String sig(int seed) => const DungeonGenerator()
        .generate(seed)
        .rooms
        .map((r) => '${r.blueprint.grid.join()}${r.optional?.grid.join()}')
        .join('|');
    expect(sig(7), sig(7));
    expect(sig(7), isNot(sig(8)));
  });

  test('20 rooms, bosses every 5th, optional rooms appear', () {
    final plan = const DungeonGenerator().generate(123);
    expect(plan.rooms.length, 20);
    for (var i = 0; i < 20; i++) {
      final isBoss = (i + 1) % 5 == 0;
      expect(
        plan.rooms[i].blueprint.purpose,
        isBoss ? RoomPurpose.boss : RoomPurpose.combat,
      );
      if (isBoss) expect(plan.rooms[i].optional, isNull);
    }
    var optional = 0;
    for (var s = 0; s < 10; s++) {
      optional += const DungeonGenerator()
          .generate(s)
          .rooms
          .where((r) => r.optional != null)
          .length;
    }
    expect(optional, greaterThan(0));
  });

  test('every room is solvable: spawn reaches doors, enemies and boss', () {
    for (var seed = 0; seed < 25; seed++) {
      final plan = const DungeonGenerator().generate(seed);
      for (final room in plan.rooms) {
        for (final bp in [room.blueprint, ?room.optional]) {
          final reach = _reachable(bp, bp.playerSpawn);
          expect(bp.isSolid(bp.playerSpawn.x, bp.playerSpawn.y), isFalse);
          expect(bp.doors.length, 4);
          for (final d in bp.doors) {
            final adj = [TilePos(d.x + 1, d.y), TilePos(d.x - 1, d.y)];
            expect(
              adj.any(reach.contains),
              isTrue,
              reason: 'seed $seed room ${bp.index} door $d',
            );
          }
          for (final e in bp.enemySpawns) {
            expect(reach.contains(e), isTrue, reason: 'enemy $e');
          }
          if (bp.purpose == RoomPurpose.boss) {
            expect(bp.bossSpawn, isNotNull);
            expect(reach.contains(bp.bossSpawn), isTrue);
          }
        }
      }
    }
  });

  test('difficulty and enemy count grow with room index', () {
    final plan = const DungeonGenerator().generate(5);
    expect(
      plan.rooms[18].blueprint.difficulty,
      greaterThan(plan.rooms[0].blueprint.difficulty),
    );
    expect(
      plan.rooms[18].blueprint.enemySpawns.length,
      greaterThanOrEqualTo(plan.rooms[0].blueprint.enemySpawns.length),
    );
  });
}
