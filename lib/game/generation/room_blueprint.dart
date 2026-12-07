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
}
