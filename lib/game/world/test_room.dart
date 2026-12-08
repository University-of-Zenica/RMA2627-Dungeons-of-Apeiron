import 'dart:ui';

import '../generation/room_blueprint.dart';

/// Collision layout of the active room, built from a generated [RoomBlueprint]
/// (or the legacy hard-coded test room).
class TestRoom {
  TestRoom._(
    this.cols,
    this.rows,
    this.tileSize,
    this.walls, [
    this.doors = const [],
  ]);

  factory TestRoom.fromBlueprint(RoomBlueprint bp, {double tileSize = 32}) {
    final walls = <Rect>[];
    final doors = <Rect>[];
    for (var y = 0; y < RoomBlueprint.rows; y++) {
      for (var x = 0; x < RoomBlueprint.cols; x++) {
        if (!bp.isSolid(x, y)) continue;
        final r = Rect.fromLTWH(x * tileSize, y * tileSize, tileSize, tileSize);
        walls.add(r);
        if (bp.grid[y][x] == 'D') doors.add(r);
      }
    }
    return TestRoom._(
      RoomBlueprint.cols,
      RoomBlueprint.rows,
      tileSize,
      walls,
      doors,
    );
  }

  factory TestRoom.build({double tileSize = 32}) {
    const cols = 24, rows = 14;
    final walls = <Rect>[];
    bool isWall(int x, int y) =>
        x == 0 ||
        y == 0 ||
        x == cols - 1 ||
        y == rows - 1 ||
        ((x == 6 || x == 17) && (y == 4 || y == 9)) ||
        (x == 11 || x == 12) && y == 6;
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        if (isWall(x, y)) {
          walls.add(
            Rect.fromLTWH(x * tileSize, y * tileSize, tileSize, tileSize),
          );
        }
      }
    }
    return TestRoom._(cols, rows, tileSize, walls);
  }

  final int cols;
  final int rows;
  final double tileSize;
  final List<Rect> walls;

  /// Door tiles; they are part of [walls] (opaque) until [unlockDoors].
  final List<Rect> doors;

  bool get doorsLocked => doors.isNotEmpty && walls.contains(doors.first);

  /// Opens every door so the player can leave (room is cleared).
  void unlockDoors() => walls.removeWhere(doors.contains);

  /// True if a circle at [c] with radius [r] overlaps a wall.
  bool hitsWall(Offset c, double r) => _hits(c, r);

  double get width => cols * tileSize;
  double get height => rows * tileSize;

  /// Moves a circle of [radius] from [from] by [delta], resolving each axis
  /// separately so the circle slides along walls.
  Offset move(Offset from, Offset delta, double radius) {
    var p = from;
    final nx = Offset(p.dx + delta.dx, p.dy);
    if (!_hits(nx, radius)) p = nx;
    final ny = Offset(p.dx, p.dy + delta.dy);
    if (!_hits(ny, radius)) p = ny;
    return p;
  }

  bool _hits(Offset c, double r) {
    for (final w in walls) {
      final cx = c.dx.clamp(w.left, w.right);
      final cy = c.dy.clamp(w.top, w.bottom);
      final dx = c.dx - cx, dy = c.dy - cy;
      if (dx * dx + dy * dy < r * r) return true;
    }
    return false;
  }
}
