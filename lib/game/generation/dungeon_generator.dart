import 'dart:math' as math;

import 'room_blueprint.dart';
import 'room_templates.dart';
import 'seeded_random.dart';

/// A main-path room plus an optional side room reachable from it.
class DungeonRoom {
  const DungeonRoom(this.blueprint, {this.optional});
  final RoomBlueprint blueprint;
  final RoomBlueprint? optional;
}

class DungeonPlan {
  const DungeonPlan(this.seed, this.rooms);
  final int seed;
  final List<DungeonRoom> rooms;
}

/// Seeded dungeon generation. Same seed → identical dungeon.
///
/// The dungeon is four acts of five rooms, each with its own theme and boss.
/// No layout is repeated on the main path of one run.
class DungeonGenerator {
  const DungeonGenerator();

  static const mainRoomCount = 20;
  static const bossEvery = 5;
  static const optionalChance = 0.35;

  DungeonPlan generate(int seed) {
    final rooms = <DungeonRoom>[];
    for (var i = 0; i < mainRoomCount; i++) {
      final isBoss = (i + 1) % bossEvery == 0;
      final main = generateRoom(
        seed,
        i,
        isBoss ? RoomPurpose.boss : RoomPurpose.combat,
      );
      RoomBlueprint? side;
      if (!isBoss && i > 0) {
        // Separate stream so optional rooms never shift main-room generation.
        final r = SeededRandom.derived(seed, [i, 777]);
        if (r.chance(optionalChance)) {
          side = generateRoom(
            seed,
            i,
            r.pick(const [
              RoomPurpose.treasure,
              RoomPurpose.shrine,
              RoomPurpose.challenge,
            ]),
          );
        }
      }
      rooms.add(DungeonRoom(main, optional: side));
    }
    return DungeonPlan(seed, rooms);
  }

  static RoomTheme themeFor(int index) =>
      RoomTheme.values[(index ~/ bossEvery) % RoomTheme.values.length];

  /// Layouts of the 16 combat rooms in order: each act mostly uses its own
  /// four, but a few are swapped between acts (and repainted in that theme).
  static List<RoomTemplate> _combatOrder(int seed) {
    final r = SeededRandom.derived(seed, [31337]);
    final order = [
      for (final theme in RoomTheme.values)
        ...r.shuffled(
          kRoomTemplates.where(
            (t) => t.kind == TemplateKind.combat && t.theme == theme,
          ),
        ),
    ];
    for (var i = 0; i < 4; i++) {
      final a = r.nextInt(order.length), b = r.nextInt(order.length);
      final tmp = order[a];
      order[a] = order[b];
      order[b] = tmp;
    }
    return order;
  }

  /// Builds one room from `(seed, index, purpose)` alone.
  RoomBlueprint generateRoom(int seed, int index, RoomPurpose purpose) {
    final r = SeededRandom.derived(seed, [index, purpose.index]);
    final theme = themeFor(index);
    final template = switch (purpose) {
      RoomPurpose.combat => _combatOrder(
        seed,
      )[(index - index ~/ bossEvery) % 16],
      RoomPurpose.boss => kRoomTemplates.firstWhere(
        (t) => t.kind == TemplateKind.boss && t.theme == theme,
      ),
      _ => kRoomTemplates.firstWhere((t) => t.kind.name == purpose.name),
    };

    final cells = _expand(template, mirrored: r.chance(0.5));
    final rows = cells.length, cols = cells.first.length;

    final spots = <TilePos>[];
    TilePos? boss;
    var spawn = const TilePos(1, 1);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final p = TilePos(x, y);
        switch (cells[y][x]) {
          case 'e':
            spots.add(p);
            cells[y][x] = '.';
          case 'B':
            boss = p;
            cells[y][x] = '.';
          case 'I':
            spawn = p;
            cells[y][x] = '.';
          case 'X':
            cells[y][x] = 'D';
        }
      }
    }

    final waves = <List<TilePos>>[];
    if (purpose == RoomPurpose.combat || purpose == RoomPurpose.challenge) {
      final int count;
      if (purpose == RoomPurpose.challenge) {
        count = 3;
      } else if (index == 0) {
        count = 1;
      } else {
        count = index < 10 || r.chance(0.5) ? 2 : 3;
      }
      for (var w = 0; w < count; w++) {
        final size = math.min(spots.length, 4 + index ~/ 6 + w);
        waves.add(r.shuffled(spots).take(size).toList());
      }
    }

    final taken = {...spots, spawn, ?boss};
    final free = <TilePos>[
      for (var y = 1; y < rows - 1; y++)
        for (var x = 1; x < cols - 1; x++)
          if (cells[y][x] == '.' && !taken.contains(TilePos(x, y)))
            TilePos(x, y),
    ];
    // Clutter gathers along the walls, like swept debris.
    final byWall = free.where(
      (p) =>
          cells[p.y][p.x - 1] == '#' ||
          cells[p.y][p.x + 1] == '#' ||
          cells[p.y - 1][p.x] == '#' ||
          cells[p.y + 1][p.x] == '#',
    );
    final decorations = {
      ...r.shuffled(byWall).take(7 + r.nextInt(5)),
      ...r.shuffled(free).take(3),
    }.toList();

    return RoomBlueprint(
      index: index,
      purpose: purpose,
      templateId: template.id,
      name: template.name,
      theme: theme,
      grid: [for (final row in cells) row.join()],
      playerSpawn: spawn,
      waves: waves,
      bossSpawn: purpose == RoomPurpose.boss ? boss : null,
      decorations: decorations,
      difficulty: 1 + 0.19 * index + 0.0025 * index * index,
    );
  }

  /// Pads ragged rows, optionally mirrors, and adds the outer wall.
  static List<List<String>> _expand(RoomTemplate t, {required bool mirrored}) {
    final width = t.rows.map((r) => r.length).reduce(math.max);
    List<String> line(String row) {
      final cells = row.padRight(width, '#').split('');
      return ['#', ...(mirrored ? cells.reversed : cells), '#'];
    }

    return [
      List.filled(width + 2, '#'),
      for (final row in t.rows) line(row),
      List.filled(width + 2, '#'),
    ];
  }
}
