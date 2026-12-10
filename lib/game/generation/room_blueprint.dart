import 'room_templates.dart';

enum RoomPurpose { combat, boss, treasure, shrine, challenge }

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
/// Grid legend: `#` wall, `.` floor, `D` door (opaque wall until unlocked).
class RoomBlueprint {
  const RoomBlueprint({
    required this.index,
    required this.purpose,
    required this.templateId,
    required this.grid,
    required this.playerSpawn,
    required this.enemySpawns,
    required this.bossSpawn,
    required this.decorations,
    required this.difficulty,
  });

  static const cols = RoomTemplate.interiorCols + 2;
  static const rows = RoomTemplate.interiorRows + 2;

  final int index;
  final RoomPurpose purpose;
  final int templateId;
  final List<String> grid;
  final TilePos playerSpawn;
  final List<TilePos> enemySpawns;
  final TilePos? bossSpawn;
  final List<TilePos> decorations;

  /// Multiplier for enemy stats; grows with [index].
  final double difficulty;

  bool isSolid(int x, int y) {
    if (x < 0 || y < 0 || x >= cols || y >= rows) return true;
    final c = grid[y][x];
    return c == '#' || c == 'D';
  }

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

  /// A reachable floor tile near the room centre that is off the door
  /// corridor, enemy spawns and decorations. Used for portals, altars, shops.
  TilePos featureSpot({int skip = 0}) {
    final taken = {...enemySpawns, ?bossSpawn, ...decorations, playerSpawn};
    final c = TilePos(cols ~/ 2, rows ~/ 2);
    final spots =
        reachableFloor()
            .where(
              (t) =>
                  !taken.contains(t) &&
                  t.x > 3 &&
                  t.x < cols - 4 &&
                  (t.y - 6.5).abs() > 1,
            )
            .toList()
          ..sort((a, b) {
            final da = (a.x - c.x).abs() + (a.y - c.y).abs();
            final db = (b.x - c.x).abs() + (b.y - c.y).abs();
            return da != db
                ? da.compareTo(db)
                : a.x != b.x
                ? a.x - b.x
                : a.y - b.y;
          });
    return spots[skip.clamp(0, spots.length - 1)];
  }
}
