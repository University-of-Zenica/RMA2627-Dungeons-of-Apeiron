import 'dart:math' as math;
import 'dart:ui';

import '../generation/room_blueprint.dart';

/// Collision and navigation of the active room, built from a generated
/// [RoomBlueprint] (or the hard-coded room used by unit tests).
class TestRoom {
  TestRoom._(
    this.cols,
    this.rows,
    this.tileSize,
    this._walk,
    this._shot, [
    this.doors = const [],
  ]);

  factory TestRoom.fromBlueprint(RoomBlueprint bp, {double tileSize = 32}) {
    final walk = List.filled(bp.cols * bp.rows, false);
    final shot = List.filled(bp.cols * bp.rows, false);
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        walk[y * bp.cols + x] = bp.isSolid(x, y);
        shot[y * bp.cols + x] = bp.blocksShots(x, y);
      }
    }
    return TestRoom._(bp.cols, bp.rows, tileSize, walk, shot, [
      for (final d in bp.doors)
        Rect.fromLTWH(d.x * tileSize, d.y * tileSize, tileSize, tileSize),
    ]);
  }

  factory TestRoom.build({double tileSize = 32}) {
    const cols = 24, rows = 14;
    final walls = [
      for (var y = 0; y < rows; y++)
        for (var x = 0; x < cols; x++)
          x == 0 || y == 0 || x == cols - 1 || y == rows - 1,
    ];
    return TestRoom._(cols, rows, tileSize, walls, walls.toList());
  }

  final int cols;
  final int rows;
  final double tileSize;

  /// Tiles that block walking / projectiles.
  final List<bool> _walk;
  final List<bool> _shot;

  /// Exit door tiles; solid until [unlockDoors].
  final List<Rect> doors;
  bool _locked = true;

  bool get doorsLocked => doors.isNotEmpty && _locked;

  double get width => cols * tileSize;
  double get height => rows * tileSize;

  /// Whole exit opening.
  Rect get exit =>
      doors.isEmpty ? Rect.zero : doors.reduce((a, b) => a.expandToInclude(b));

  /// Opens the exit so the player can leave (room is cleared).
  void unlockDoors() {
    _locked = false;
    for (final d in doors) {
      final i = _index(d.center);
      _walk[i] = false;
      _shot[i] = false;
    }
  }

  int _index(Offset p) =>
      (p.dy ~/ tileSize).clamp(0, rows - 1) * cols +
      (p.dx ~/ tileSize).clamp(0, cols - 1);

  bool _solid(List<bool> grid, int x, int y) =>
      x < 0 || y < 0 || x >= cols || y >= rows || grid[y * cols + x];

  /// True if a circle at [c] with radius [r] overlaps something solid.
  bool hitsWall(Offset c, double r) => _hits(_walk, c, r);

  /// Same for projectiles, which fly over pits.
  bool stopsShot(Offset c, double r) => _hits(_shot, c, r);

  /// Moves a circle of [radius] from [from] by [delta], resolving each axis
  /// separately so the circle slides along walls.
  Offset move(Offset from, Offset delta, double radius) {
    var p = from;
    final nx = Offset(p.dx + delta.dx, p.dy);
    if (!hitsWall(nx, radius)) p = nx;
    final ny = Offset(p.dx, p.dy + delta.dy);
    if (!hitsWall(ny, radius)) p = ny;
    return p;
  }

  bool _hits(List<bool> grid, Offset c, double r) {
    final x0 = ((c.dx - r) / tileSize).floor();
    final x1 = ((c.dx + r) / tileSize).floor();
    final y0 = ((c.dy - r) / tileSize).floor();
    final y1 = ((c.dy + r) / tileSize).floor();
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (!_solid(grid, x, y)) continue;
        final dx = c.dx - c.dx.clamp(x * tileSize, (x + 1) * tileSize);
        final dy = c.dy - c.dy.clamp(y * tileSize, (y + 1) * tileSize);
        if (dx * dx + dy * dy < r * r) return true;
      }
    }
    return false;
  }

  /// Phase Step: the free spot nearest to [from] + [delta] that a circle of
  /// [r] fits in, inside the outer walls (so never behind a locked door).
  /// Walks back towards [from]; null if nothing on the way is free.
  Offset? phaseSpot(Offset from, Offset delta, double r) {
    final len = delta.distance;
    if (len < 1) return null;
    final steps = (len / 4).ceil();
    for (var i = steps; i > 0; i--) {
      final p = from + delta * (i / steps);
      if (p.dx < tileSize + r ||
          p.dy < tileSize + r ||
          p.dx > width - tileSize - r ||
          p.dy > height - tileSize - r) {
        continue;
      }
      if (!hitsWall(p, r)) return p;
    }
    return null;
  }

  /// True if a circle of radius [r] can travel straight from [a] to [b].
  bool clearPath(Offset a, Offset b, double r, {bool shot = false}) {
    final d = b - a;
    final steps = math.max(1, (d.distance / 10).ceil());
    for (var i = 1; i <= steps; i++) {
      if (_hits(shot ? _shot : _walk, a + d * (i / steps), r)) return false;
    }
    return true;
  }

  // ---- navigation ----

  final _fields = <int, List<int>>{};

  /// Breadth-first distance (in tiles) from every walkable tile to [target].
  /// Cached per target tile, so all enemies share one search.
  List<int> _field(int target) {
    final cached = _fields[target];
    if (cached != null) return cached;
    if (_fields.length > 6) _fields.clear();
    final dist = List.filled(cols * rows, -1);
    dist[target] = 0;
    final queue = [target];
    for (var head = 0; head < queue.length; head++) {
      final i = queue[head];
      final x = i % cols, y = i ~/ cols;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        if (_solid(_walk, x + dx, y + dy)) continue;
        final n = i + dx + dy * cols;
        if (dist[n] >= 0) continue;
        dist[n] = dist[i] + 1;
        queue.add(n);
      }
    }
    return _fields[target] = dist;
  }

  /// Direction (not normalised) to walk from [from] to reach [to] around
  /// walls and pits; straight ahead when nothing is in the way.
  Offset steer(Offset from, Offset to, double radius) {
    if (clearPath(from, to, radius)) return to - from;
    final field = _field(_index(to));
    final x = from.dx ~/ tileSize, y = from.dy ~/ tileSize;
    var best = field[_index(from)];
    if (best < 0) best = 1 << 20;
    Offset? next;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (_solid(_walk, x + dx, y + dy)) continue;
      final d = field[(y + dy) * cols + x + dx];
      if (d >= 0 && d < best) {
        best = d;
        next = Offset((x + dx + .5) * tileSize, (y + dy + .5) * tileSize);
      }
    }
    if (next == null) return to - from;
    // Off-centre next to a corner: line up with the tile centre first, so a
    // wide body does not get stuck on the edge.
    if (!clearPath(from, next, radius)) {
      final centre = Offset((x + .5) * tileSize, (y + .5) * tileSize);
      if ((centre - from).distance > 1.5) return centre - from;
    }
    return next - from;
  }
}
