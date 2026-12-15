import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/generation/palette.dart';
import 'package:dungeons_of_apeiron/game/generation/room_blueprint.dart';
import 'package:dungeons_of_apeiron/game/generation/room_templates.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gen = DungeonGenerator();

  test('templates are well formed and unique', () {
    expect(kRoomTemplates.map((t) => t.id).toSet().length, 62);
    expect(kRoomTemplates.map((t) => t.name).toSet().length, 62);
    expect(
      kRoomTemplates.where((t) => t.kind == TemplateKind.combat).length,
      50,
    );
    expect(
      kRoomTemplates.map((t) => t.rows.join()).toSet().length,
      kRoomTemplates.length,
    );
    for (final t in kRoomTemplates) {
      final why = '${t.id} ${t.name}';
      expect(t.rows.map((r) => r.length).toSet().length, 1, reason: why);
      expect('I'.allMatches(t.rows.join()).length, 1, reason: why);
      expect('XX'.allMatches(t.rows.first).length, 1, reason: why);
      expect(t.rows.skip(1).join().contains('X'), isFalse, reason: why);
    }
  });

  test('same seed gives the same dungeon', () {
    final a = gen.generate(42), b = gen.generate(42), c = gen.generate(43);
    for (var i = 0; i < 60; i++) {
      final x = a.room(i).blueprint, y = b.room(i).blueprint;
      expect(x.grid, y.grid);
      expect(x.waves, y.waves);
      expect(x.palette.floor, y.palette.floor);
      expect(a.room(i).optional?.grid, b.room(i).optional?.grid);
    }
    expect([
      for (var i = 0; i < 10; i++) a.room(i).blueprint.name,
    ], isNot([for (var i = 0; i < 10; i++) c.room(i).blueprint.name]));
  });

  test('boss every 10 rooms, superboss every 50, each followed by a shop', () {
    final plan = gen.generate(7);
    for (var i = 0; i < 120; i++) {
      final room = plan.room(i);
      final n = i + 1;
      expect(
        room.blueprint.purpose,
        n % 50 == 0
            ? RoomPurpose.superboss
            : n % 10 == 0
            ? RoomPurpose.boss
            : RoomPurpose.combat,
      );
      expect(room.shop != null, n % 10 == 0);
      if (n % 10 == 0) expect(room.blueprint.bossSpawn, isNotNull);
    }
  });

  test('all 50 layouts appear before one repeats, never close together', () {
    final plan = gen.generate(99);
    final ids = [
      for (var i = 0; i < 160; i++)
        if (plan.room(i).blueprint.purpose == RoomPurpose.combat)
          plan.room(i).blueprint.templateId,
    ];
    expect(ids.take(50).toSet().length, 50);
    for (var i = 0; i < ids.length; i++) {
      expect(ids.skip(i + 1).take(24), isNot(contains(ids[i])));
    }
  });

  test('every room is passable, for all layouts and mirrorings', () {
    final seen = <int>{};
    for (final seed in [1, 2, 3, 4, 5, 6]) {
      final plan = gen.generate(seed);
      for (var i = 0; i < 70; i++) {
        final r = plan.room(i);
        for (final bp in [r.blueprint, ?r.optional, ?r.shop]) {
          seen.add(bp.templateId);
          final why = 'seed $seed room $i ${bp.name}';
          final floor = bp.reachableFloor();
          expect(bp.doors.length, 2, reason: why);
          for (final d in bp.doors) {
            expect(floor, contains(TilePos(d.x, d.y + 1)), reason: why);
          }
          for (final s in [...bp.enemySpawns, ?bp.bossSpawn]) {
            expect(floor, contains(s), reason: '$why spawn $s');
          }
          // Nothing walkable may touch the edge of the map.
          for (final t in floor) {
            expect(t.x > 0 && t.y > 0, isTrue, reason: why);
            expect(t.x < bp.cols - 1 && t.y < bp.rows - 1, isTrue, reason: why);
          }
          expect(floor, contains(bp.featureSpot(skip: 6)), reason: why);
        }
      }
    }
    expect(seen.length, kRoomTemplates.length, reason: 'all layouts used');
  });

  test('rooms of a bundle share style and colours, neighbours differ', () {
    final plan = gen.generate(5);
    for (var b = 0; b < 12; b++) {
      final first = plan.room(b * 10).blueprint;
      for (var i = 1; i < 10; i++) {
        final bp = plan.room(b * 10 + i).blueprint;
        expect(bp.theme, first.theme);
        expect(bp.palette.floor, first.palette.floor);
      }
      expect(
        plan.room(b * 10 + 10).blueprint.palette.name,
        isNot(first.palette.name),
      );
    }
  });

  test('palettes are muted and monsters stand out from the floor', () {
    for (var seed = 0; seed < 60; seed++) {
      for (var b = 0; b < 14; b++) {
        final p = DungeonPalette.forBundle(seed, b);
        final floor = HSLColor.fromColor(Color(p.floor));
        expect(floor.saturation, lessThan(0.3));
        expect(floor.lightness, inInclusiveRange(0.25, 0.4));
        for (final c in p.mobColors) {
          final mob = HSLColor.fromColor(Color(c));
          final d = (mob.hue - floor.hue).abs();
          expect(d > 180 ? 360 - d : d, greaterThan(60), reason: p.name);
          expect(mob.lightness - floor.lightness, greaterThan(0.2));
        }
      }
    }
  });

  test('difficulty and crowd size grow', () {
    final plan = gen.generate(11);
    double at(int i) => plan.room(i).blueprint.difficulty;
    expect(at(40), greaterThan(at(10)));
    expect(at(100), greaterThan(at(40)));
    expect(
      plan.room(44).blueprint.enemySpawns.length,
      greaterThan(plan.room(0).blueprint.enemySpawns.length),
    );
  });
}
