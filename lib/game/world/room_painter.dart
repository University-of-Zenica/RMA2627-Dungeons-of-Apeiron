import 'dart:ui';

import '../art/game_art.dart';
import '../generation/palette.dart';
import '../generation/room_blueprint.dart';
import '../generation/room_templates.dart';
import '../generation/seeded_random.dart';

/// Colours and mood of a room: the bundle's random palette plus what its
/// building style fixes (lava is always lava).
class ThemeLook {
  const ThemeLook({
    required this.floor,
    required this.floorLight,
    required this.floorDark,
    required this.grout,
    required this.edgeFloor,
    required this.inlay,
    required this.wallTop,
    required this.wallTopDark,
    required this.trim,
    required this.trimDark,
    required this.brick,
    required this.brickLight,
    required this.brickDark,
    required this.pit,
    required this.pitLight,
    required this.light,
    required this.ambient,
    required this.banner,
    required this.mote,
    required this.clutter,
  });

  final int floor, floorLight, floorDark, grout, edgeFloor, inlay;
  final int wallTop, wallTopDark, trim, trimDark;
  final int brick, brickLight, brickDark;
  final int pit, pitLight;

  /// Torch colour, darkness colour (with alpha), floating dust colour.
  final int light, ambient, banner, mote;
  final List<String> clutter;

  factory ThemeLook.of(RoomTheme theme, DungeonPalette p) {
    final (int pit, int pitLight) = switch (theme) {
      RoomTheme.forge => (0xFFB83A10, 0xFFFFC040),
      RoomTheme.drowned || RoomTheme.grotto => (
        DungeonPalette.hsl(p.floorHue * 0.3 + 135, 0.45, 0.17),
        DungeonPalette.hsl(p.floorHue * 0.3 + 130, 0.4, 0.42),
      ),
      _ => (p.pit, p.pitLight),
    };
    return ThemeLook(
      floor: p.floor,
      floorLight: p.floorLight,
      floorDark: p.floorDark,
      grout: p.grout,
      edgeFloor: p.edgeFloor,
      inlay: p.inlay,
      wallTop: p.wallTop,
      wallTopDark: p.wallTopDark,
      trim: p.trim,
      trimDark: p.trimDark,
      brick: p.brick,
      brickLight: p.brickLight,
      brickDark: p.brickDark,
      pit: pit,
      pitLight: pitLight,
      light: p.light,
      ambient: p.ambient,
      banner: p.banner,
      mote: (p.mote & 0xFFFFFF) | 0x60000000,
      clutter: switch (theme) {
        RoomTheme.crypt => const ['rubble', 'bones', 'bones', 'planks', 'web'],
        RoomTheme.drowned => const ['mushrooms', 'rubble', 'bones', 'web'],
        RoomTheme.library => const ['books', 'books', 'web', 'rubble'],
        RoomTheme.forge => const ['ingots', 'rubble', 'planks', 'ingots'],
        RoomTheme.prison => const ['bones', 'planks', 'web', 'bones'],
        RoomTheme.grotto => const ['mushrooms', 'mushrooms', 'rubble'],
      },
    );
  }
}

/// A light source in world units of the 16 px artwork.
class RoomLight {
  const RoomLight(this.at, this.radius, {this.torch = false});
  final Offset at;
  final double radius;

  /// Wall torches and candles also get an animated flame.
  final bool torch;
}

/// Bakes everything static in a room (floor, walls, pits, clutter) into one
/// image at 16 px per tile, so drawing a room costs a single image per frame.
class RoomPainter {
  RoomPainter(this.bp, int seed)
    : look = ThemeLook.of(bp.theme, bp.palette),
      _r = SeededRandom.derived(seed, [bp.index, bp.templateId, 5150]);

  static const t = 16.0;

  final RoomBlueprint bp;
  final ThemeLook look;
  final SeededRandom _r;
  final lights = <RoomLight>[];
  final _p = Paint()..isAntiAlias = false;
  late Canvas _c;

  bool _wall(int x, int y) => bp.isWall(x, y);

  /// Wall tile whose brick face is visible (something open lies below).
  bool _face(int x, int y) => _wall(x, y) && !_wall(x, y + 1);
  bool _top(int x, int y) => _wall(x, y) && _wall(x, y + 1);
  bool _pit(int x, int y) => bp.at(x, y) == '~';

  void _rect(num x, num y, num w, num h, int color) => _c.drawRect(
    Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
    _p..color = Color(color),
  );

  Image paint() {
    final rec = PictureRecorder();
    _c = Canvas(rec);
    _rect(0, 0, bp.cols * t, bp.rows * t, 0xFF000000);
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        if (_wall(x, y)) continue;
        _pit(x, y) ? _paintPit(x, y) : _paintFloor(x, y);
      }
    }
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        if (!_wall(x, y)) _paintShade(x, y);
      }
    }
    _paintClutter();
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        if (_top(x, y)) _paintTop(x, y);
        if (_face(x, y)) _paintFace(x, y);
      }
    }
    _decorateWalls();
    _collectFloorLights();
    _fillDarkCorners();
    final picture = rec.endRecording();
    final image = picture.toImageSync(bp.cols * 16, bp.rows * 16);
    picture.dispose();
    return image;
  }

  void _paintFloor(int tx, int ty) {
    final x = tx * t, y = ty * t;
    final cell = bp.at(tx, ty);
    final nearWall =
        _wall(tx - 1, ty) ||
        _wall(tx + 1, ty) ||
        _wall(tx, ty - 1) ||
        _wall(tx, ty + 1);
    final inlay = cell == ',';
    final base = inlay
        ? look.inlay
        : nearWall
        ? look.edgeFloor
        : look.floor;
    _rect(x, y, t, t, look.grout);
    final roll = _r.nextInt(12);
    final library = bp.theme == RoomTheme.library;
    if (library && !inlay && !nearWall) {
      // Wooden boards.
      for (var i = 0; i < 4; i++) {
        _rect(x, y + i * 4, t, 3, _shift(base, _r.nextInt(9) - 4));
        _rect(x, y + i * 4, t, 1, _shift(look.floorLight, -8));
        _rect(x + (i * 7 + tx * 5) % 16, y + i * 4, 1, 3, look.grout);
      }
    } else if (roll < 2 && !inlay) {
      // Four small cobbles.
      for (var i = 0; i < 4; i++) {
        final cx = x + (i % 2) * 8, cy = y + (i ~/ 2) * 8;
        _rect(cx, cy, 7, 7, _shift(base, _r.nextInt(13) - 6));
        _rect(cx, cy, 7, 1, _shift(base, 16));
      }
    } else {
      final c = _shift(base, _r.nextInt(9) - 4);
      _rect(x, y, 15, 15, c);
      _rect(x, y, 15, 1, _shift(c, 16));
      _rect(x, y, 1, 15, _shift(c, 10));
      _rect(x + 14, y + 1, 1, 14, _shift(c, -12));
      _rect(x + 1, y + 14, 14, 1, _shift(c, -14));
      if (inlay) {
        _rect(x + 4, y + 4, 7, 7, _shift(c, -14));
        _rect(x + 6, y + 6, 3, 3, _shift(c, 26));
      }
      // Worn specks and cracks.
      for (var i = _r.nextInt(5); i > 0; i--) {
        _rect(
          x + 2 + _r.nextInt(11),
          y + 2 + _r.nextInt(11),
          1 + _r.nextInt(2),
          1,
          _shift(c, _r.nextInt(2) == 0 ? -12 : 9),
        );
      }
      if (roll == 11) {
        var cx = x + 3 + _r.nextInt(8), cy = y + 2;
        for (var i = 0; i < 9; i++) {
          _rect(cx, cy, 1, 1, look.grout);
          cy += 1;
          cx += _r.nextInt(3) - 1;
        }
        if (bp.theme == RoomTheme.forge) {
          _rect(cx - 1, cy - 2, 2, 1, 0xFFE06020);
        }
      }
    }
    final damp = bp.theme == RoomTheme.drowned || bp.theme == RoomTheme.grotto;
    if (damp && _r.nextInt(5) == 0) {
      for (var i = 0; i < 7; i++) {
        _rect(
          x + _r.nextInt(14),
          y + _r.nextInt(14),
          2,
          1,
          _r.nextInt(2) == 0 ? 0xFF4E7A3E : 0xFF3D6234,
        );
      }
    }
    if (cell == 'g') {
      _rect(x, y, t, t, 0xFF14151A);
      for (var i = 1; i < 16; i += 4) {
        _rect(x + i, y, 2, t, 0xFF50545F);
        _rect(x, y + i, t, 1, 0xFF6A6F7C);
      }
    }
  }

  void _paintPit(int tx, int ty) {
    final x = tx * t, y = ty * t;
    _rect(x, y, t, t, look.pit);
    final liquid = const {
      RoomTheme.drowned,
      RoomTheme.grotto,
      RoomTheme.forge,
    }.contains(bp.theme);
    for (var i = 0; i < (liquid ? 4 : 2); i++) {
      _rect(
        x + _r.nextInt(12),
        y + _r.nextInt(15),
        2 + _r.nextInt(3),
        1,
        _blend(look.pit, look.pitLight, liquid ? 0.35 : 0.5),
      );
    }
    // Broken stone lip where the floor drops off.
    if (!_pit(tx, ty - 1)) {
      _rect(x, y, t, 6, look.floorDark);
      for (var i = 0; i < 4; i++) {
        _rect(x + i * 4, y, 3, 4 + _r.nextInt(3), _shift(look.edgeFloor, 4));
      }
      _rect(x, y, t, 1, look.floorLight);
      _rect(x, y + 7, t, 1, _blend(look.pit, look.pitLight, 0.6));
    }
    if (!_pit(tx - 1, ty)) _rect(x, y, 2, t, look.floorDark);
    if (!_pit(tx + 1, ty)) _rect(x + 14, y, 2, t, look.floorDark);
    if (!_pit(tx, ty + 1)) _rect(x, y + 14, t, 2, look.floorLight);
  }

  /// Soft contact shadows next to walls and under solid props.
  void _paintShade(int tx, int ty) {
    final x = tx * t, y = ty * t;
    if (_wall(tx, ty - 1)) {
      _rect(x, y, t, 4, 0x55000000);
      _rect(x, y + 4, t, 3, 0x30000000);
    }
    if (_wall(tx - 1, ty)) {
      _rect(x, y, 4, t, 0x48000000);
      _rect(x + 4, y, 2, t, 0x24000000);
    }
    if (_wall(tx + 1, ty)) _rect(x + 14, y, 2, t, 0x28000000);
    if ('PSbtc'.contains(bp.at(tx, ty))) {
      _c.drawOval(
        Rect.fromLTWH(x - 1, y + 5, 18, 11),
        _p..color = const Color(0x60000000),
      );
    }
  }

  void _paintTop(int tx, int ty) {
    final x = tx * t, y = ty * t;
    // Deep inside the rock there is nothing to see.
    var open = false;
    for (var dy = -2; dy <= 3 && !open; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        if (!_wall(tx + dx, ty + dy)) open = true;
      }
    }
    if (!open) return _rect(x, y, t, t, 0xFF070606);
    _rect(x, y, t, t, look.wallTopDark);
    for (var row = 0; row < 4; row++) {
      final shift = row.isEven ? 0 : 4;
      for (var i = -1; i < 3; i++) {
        final bx = i * 8 + shift;
        final x0 = bx.clamp(0, 16), x1 = (bx + 7).clamp(0, 16);
        if (x1 <= x0) continue;
        _rect(
          x + x0,
          y + row * 4,
          x1 - x0,
          3,
          _shift(look.wallTop, _r.nextInt(9) - 4),
        );
      }
    }
    // Light stone trim along every edge that meets the room.
    final l = !_top(tx - 1, ty), r = !_top(tx + 1, ty);
    final u = !_top(tx, ty - 1), d = !_top(tx, ty + 1);
    if (u) _trim(x, y, t, 3);
    if (l) _trim(x, y, 3, t);
    if (r) _trim(x + 13, y, 3, t);
    if (d) _trim(x, y + 13, t, 3);
    for (final (dx, dy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      if (_top(tx + dx, ty) && _top(tx, ty + dy) && !_top(tx + dx, ty + dy)) {
        _trim(x + (dx > 0 ? 13 : 0), y + (dy > 0 ? 13 : 0), 3, 3);
      }
    }
  }

  void _trim(double x, double y, double w, double h) {
    _rect(x, y, w, h, look.trim);
    if (w > h) {
      _rect(x, y + h - 1, w, 1, look.trimDark);
      _rect(x + _r.nextInt(12), y, 1, h, look.trimDark);
    } else {
      _rect(x + w - 1, y, 1, h, look.trimDark);
      _rect(x, y + _r.nextInt(h.round()), w, 1, look.trimDark);
    }
  }

  void _paintFace(int tx, int ty) {
    final x = tx * t, y = ty * t;
    _rect(x, y, t, t, look.brickDark);
    for (var row = 0; row < 3; row++) {
      final by = y + 3 + row * 4;
      final shift = row.isEven ? 0 : 4;
      for (var i = -1; i < 3; i++) {
        final bx = i * 8 + shift;
        final x0 = bx.clamp(0, 16), x1 = (bx + 7).clamp(0, 16);
        if (x1 <= x0) continue;
        final c = _shift(look.brick, _r.nextInt(13) - 6);
        _rect(x + x0, by, x1 - x0, 3, c);
        _rect(x + x0, by, x1 - x0, 1, _blend(c, look.brickLight, 0.6));
      }
    }
    _rect(x, y + 15, t, 1, 0xFF100C0B);
    _trim(x, y, t, 3);
    if (!_wall(tx - 1, ty)) _rect(x, y, 1, t, 0xFF100C0B);
    if (!_wall(tx + 1, ty)) _rect(x + 15, y, 1, t, 0xFF100C0B);
  }

  /// Torches at regular intervals, banners, arrow slits and cracks between.
  void _decorateWalls() {
    final door = bp.doors;
    for (var y = 1; y < bp.rows; y++) {
      var sinceTorch = 2 + _r.nextInt(2);
      for (var x = 1; x < bp.cols - 1; x++) {
        final open = _face(x, y) && !'~'.contains(bp.at(x, y + 1));
        if (!open || door.any((d) => d.y == y && (d.x - x).abs() <= 1)) {
          sinceTorch++;
          continue;
        }
        final px = x * t, py = y * t;
        sinceTorch++;
        if (sinceTorch >= 5 && _face(x - 1, y) && _face(x + 1, y)) {
          sinceTorch = 0;
          _image('torch', px + 5, py + 1);
          lights.add(RoomLight(Offset(px + 8.5, py + 4), 62, torch: true));
          continue;
        }
        switch (_r.nextInt(9)) {
          case 0:
            _banner(px + 3, py + 2);
          case 1:
            _rect(px + 5, py + 5, 6, 10, look.trimDark);
            _rect(px + 6, py + 4, 4, 1, look.trimDark);
            _rect(px + 6, py + 6, 4, 9, 0xFF0C0A0A);
          case 2:
            _rect(px + 4, py + 7, 5, 3, look.brickDark);
            _rect(px + 7, py + 9, 4, 2, look.brickDark);
          case 3 when bp.theme == RoomTheme.drowned:
            _rect(px + 6, py + 4, 3, 2, 0xFF1C2420);
            _rect(px + 7, py + 6, 1, 10, 0xFF5AB0A8);
          case 3 || 4 when bp.theme == RoomTheme.prison:
            // Hanging chains.
            for (final cx in const [4, 11]) {
              for (var i = 0; i < 4 + _r.nextInt(2); i++) {
                _rect(px + cx, py + 3 + i * 2.5, 2, 2, 0xFF7A7E8A);
                _rect(px + cx, py + 3 + i * 2.5, 1, 1, 0xFFA8ACB8);
              }
            }
          case 3 || 4 when bp.theme == RoomTheme.grotto:
            // Roots and vines.
            for (var i = 0; i < 4; i++) {
              final len = 4 + _r.nextInt(8);
              _rect(px + 1 + i * 4, py + 2, 1, len, 0xFF3D6234);
              _rect(px + 2 + i * 4, py + len - 1, 1, 2, 0xFF5C8A4A);
            }
        }
      }
    }
    for (final d in door.take(1)) {
      final x = (d.x + 1) * t, y = d.y * t;
      for (final side in const [-25.0, 18.0]) {
        _image('torch', x + side, y + 1);
        lights.add(RoomLight(Offset(x + side + 3.5, y + 4), 70, torch: true));
      }
    }
  }

  void _banner(double x, double y) {
    final c = look.banner;
    _rect(x, y, 10, 1, 0xFF8A7A50);
    _rect(x + 1, y + 1, 8, 10, c);
    _rect(x + 1, y + 1, 1, 10, _shift(c, 24));
    _rect(x + 7, y + 1, 2, 10, _shift(c, -20));
    _rect(x + 1, y + 11, 3, 2, c);
    _rect(x + 6, y + 11, 3, 2, _shift(c, -20));
    _rect(x + 4, y + 4, 2, 4, 0xFFD8B860);
    _rect(x + 3, y + 5, 4, 1, 0xFFD8B860);
  }

  void _paintClutter() {
    for (final d in bp.decorations) {
      final name = _r.pick(look.clutter);
      // Webs only make sense in a top-left corner.
      final corner = _wall(d.x - 1, d.y) && _wall(d.x, d.y - 1);
      if (name == 'web') {
        _image(corner ? 'web' : look.clutter.first, d.x * t + 1, d.y * t + 3);
      } else {
        _image(name, d.x * t + _r.nextInt(3), d.y * t + 2 + _r.nextInt(3));
      }
    }
    // Where the hero came in: a trapdoor with a ladder.
    final ladder = GameArt.still('floor_ladder');
    if (ladder != null) {
      _c.drawImage(
        ladder.image,
        Offset(bp.playerSpawn.x * t, bp.playerSpawn.y * t),
        GameArt.pixelPaint,
      );
    }
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        if (bp.at(x, y) == 'i') _image('candles', x * t + 2, y * t + 2);
      }
    }
  }

  void _collectFloorLights() {
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        final c = bp.at(x, y);
        final at = Offset(x * t + 8, y * t + 8);
        if (c == 'i') {
          lights.add(RoomLight(at - const Offset(0, 4), 48, torch: true));
        }
        // Lava lights its surroundings.
        if (c == '~' && bp.theme == RoomTheme.forge && (x + y * 2) % 3 == 0) {
          lights.add(RoomLight(at, 36));
        }
      }
    }
  }

  /// Candles along the walls wherever no other light reaches.
  void _fillDarkCorners() {
    for (var y = bp.rows - 2; y > 0; y--) {
      for (var x = 1; x < bp.cols - 1; x++) {
        final free = '.,'.contains(bp.at(x, y));
        final byWall = _wall(x - 1, y) || _wall(x + 1, y) || _wall(x, y + 1);
        if (!free || !byWall) continue;
        // Keep the entrance itself clear.
        final spawn = bp.playerSpawn;
        if ((x - spawn.x).abs() < 2 && (y - spawn.y).abs() < 3) continue;
        final at = Offset(x * t + 8, y * t + 6);
        if (lights.any((l) => (l.at - at).distance < 92)) continue;
        _image('candles', x * t + 2, y * t + 2);
        lights.add(RoomLight(at - const Offset(0, 2), 54, torch: true));
      }
    }
  }

  void _image(String prop, double x, double y) =>
      _c.drawImage(GameArt.prop(prop), Offset(x, y), GameArt.pixelPaint);

  static int _shift(int c, int by) {
    int ch(int s) => (((c >> s) & 0xFF) + by).clamp(0, 255) << s;
    return 0xFF000000 | ch(16) | ch(8) | ch(0);
  }

  static int _blend(int a, int b, double f) =>
      Color.lerp(Color(a), Color(b), f)!.toARGB32();
}
