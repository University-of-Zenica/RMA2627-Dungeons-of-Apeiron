import 'palette.dart';
import 'room_templates.dart';

enum RoomPurpose {
  combat,
  boss,
  superboss,
  treasure,
  shrine,
  challenge,
  shop;

  bool get isBoss => this == boss || this == superboss;
}

/// A tile position inside a room grid.
class TilePos {
  const TilePos(this.x, this.y);
  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is TilePos && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x,$y)';
}

/// Pure-data description of one room, consumed by the Flame layer.
/// [grid] uses the template legend, with `D` for the exit door tiles and
/// spawn markers replaced by floor.
class RoomBlueprint {
  const RoomBlueprint({
    required this.index,
    required this.purpose,
    required this.templateId,
    required this.name,
    required this.theme,
    required this.palette,
    required this.grid,
    required this.playerSpawn,
    required this.waves,
    required this.bossSpawn,
    required this.decorations,
    required this.difficulty,
  });

  final int index;
  final RoomPurpose purpose;
  final int templateId;
  final String name;
  final RoomTheme theme;
  final DungeonPalette palette;
  final List<String> grid;
  final TilePos playerSpawn;

  /// Enemy spawn tiles per wave; the next wave arrives once the current one
  /// is nearly dead.
  final List<List<TilePos>> waves;
  final TilePos? bossSpawn;

  /// Floor tiles that get harmless clutter (rubble, bones...).
  final List<TilePos> decorations;

  /// Multiplier for enemy stats; grows with [index].
  final double difficulty;

  static const _solid = '#DPSbtc~';
  static const _blocksShots = '#DPSbtc';

  int get cols => grid.first.length;
  int get rows => grid.length;
  List<TilePos> get enemySpawns => [for (final w in waves) ...w];

  String at(int x, int y) =>
      x < 0 || y < 0 || x >= cols || y >= rows ? '#' : grid[y][x];

  /// Blocks walking (the exit counts as solid until it is unlocked).
  bool isSolid(int x, int y) => _solid.contains(at(x, y));

  /// Blocks projectiles; pits do not.
  bool blocksShots(int x, int y) => _blocksShots.contains(at(x, y));

  bool isWall(int x, int y) => at(x, y) == '#' || at(x, y) == 'D';

  List<TilePos> get doors => [
    for (var y = 0; y < rows; y++)
      for (var x = 0; x < cols; x++)
        if (grid[y][x] == 'D') TilePos(x, y),
  ];

  /// Floor tiles reachable from the player spawn (door tiles count as walls).
  Set<TilePos> reachableFloor() {
    final seen = <TilePos>{playerSpawn};
    final queue = [playerSpawn];
    while (queue.isNotEmpty) {
      final t = queue.removeLast();
      for (final n in [
        TilePos(t.x + 1, t.y),
        TilePos(t.x - 1, t.y),
        TilePos(t.x, t.y + 1),
        TilePos(t.x, t.y - 1),
      ]) {
        if (!isSolid(n.x, n.y) && seen.add(n)) queue.add(n);
      }
    }
    return seen;
  }

  /// A reachable plain floor tile near the room centre, away from the
  /// entrance and the exit. Used for portals, altars and the merchant.
  TilePos featureSpot({int skip = 0}) {
    final door = doors.first;
    bool near(TilePos a, TilePos b) =>
        (a.x - b.x).abs() <= 2 && (a.y - b.y).abs() <= 2;
    final spots =
        reachableFloor()
            .where(
              (t) =>
                  '.,'.contains(at(t.x, t.y)) &&
                  !near(t, playerSpawn) &&
                  !near(t, door),
            )
            .toList()
          ..sort((a, b) {
            final da = (a.x - cols ~/ 2).abs() + (a.y - rows ~/ 2).abs();
            final db = (b.x - cols ~/ 2).abs() + (b.y - rows ~/ 2).abs();
            return da != db
                ? da.compareTo(db)
                : a.x != b.x
                ? a.x - b.x
                : a.y - b.y;
          });
    return spots[skip.clamp(0, spots.length - 1)];
  }
}
