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
class DungeonGenerator {
  const DungeonGenerator();

  static const mainRoomCount = 20;
  static const bossEvery = 5;
  static const optionalChance = 0.3;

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

  /// Builds one room from `(seed, roomIndex, purpose)` alone.
  RoomBlueprint generateRoom(int seed, int index, RoomPurpose purpose) {
    final r = SeededRandom.derived(seed, [index, purpose.index]);
    final pool = purpose == RoomPurpose.boss
        ? kRoomTemplates.where((t) => t.bossSuitable).toList()
        : kRoomTemplates;
    final template = r.pick(pool);

    // Full grid: outer wall + interior, doors in the middle of left/right walls.
    const cols = RoomBlueprint.cols, rows = RoomBlueprint.rows;
    final cells = [
      for (var y = 0; y < rows; y++) List<String>.filled(cols, '#'),
    ];
    final spots = <TilePos>[];
    TilePos? boss;
    for (var iy = 0; iy < RoomTemplate.interiorRows; iy++) {
      for (var ix = 0; ix < RoomTemplate.interiorCols; ix++) {
        final c = template.rows[iy][ix];
        final pos = TilePos(ix + 1, iy + 1);
        if (c == '#') continue;
        cells[pos.y][pos.x] = '.';
        if (c == 'e') spots.add(pos);
        if (c == 'B') boss = pos;
      }
    }
    for (final y in const [6, 7]) {
      cells[y][0] = 'D';
      cells[y][cols - 1] = 'D';
    }

    final difficulty = 1 + 0.08 * index;
    final hasEnemies =
        purpose == RoomPurpose.combat || purpose == RoomPurpose.challenge;
    var enemies = <TilePos>[];
    if (hasEnemies) {
      var count = 3 + index ~/ 4;
      if (purpose == RoomPurpose.challenge) count += 3;
      count = count.clamp(3, spots.length);
      enemies = r.shuffled(spots).take(count).toList();
    }

    // Decorations: random free floor tiles away from spawns.
    const playerSpawn = TilePos(2, 6);
    final taken = {...enemies, playerSpawn, ?boss};
    final free = <TilePos>[
      for (var y = 1; y < rows - 1; y++)
        for (var x = 1; x < cols - 1; x++)
          if (cells[y][x] == '.' &&
              !taken.contains(TilePos(x, y)) &&
              (x > 3 && x < cols - 4 || (y != 6 && y != 7)))
            TilePos(x, y),
    ];
    final decorations = r.shuffled(free).take(4 + r.nextInt(5)).toList();

    return RoomBlueprint(
      index: index,
      purpose: purpose,
      templateId: template.id,
      grid: [for (final row in cells) row.join()],
      playerSpawn: playerSpawn,
      enemySpawns: enemies,
      bossSpawn: purpose == RoomPurpose.boss ? boss : null,
      decorations: decorations,
      difficulty: difficulty,
    );
  }
}
