import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../game/art/game_art.dart';
import '../game/generation/dungeon_generator.dart';
import '../game/world/room_painter.dart';

/// A real dungeon room, baked by the same painter as the game, so the menus
/// sit in the very place the player is about to enter.
class DungeonScene {
  DungeonScene._(this.image, this.lights, this.ambient, this.light);

  final ui.Image image;
  final List<RoomLight> lights;
  final Color ambient, light;

  static Future<DungeonScene>? _loading;

  /// The baked scene once it is ready (screens after the first skip the
  /// fade-in).
  static DungeonScene? current;

  /// Loads the artwork and bakes the room once per app run.
  static Future<DungeonScene> load() =>
      _loading ??= _bake().then((s) => current = s);

  static Future<DungeonScene> _bake() async {
    await GameArt.load();
    final plan = const DungeonGenerator().generate(_seed);
    // The room with the most torches among the first few, for warm light.
    RoomPainter? best;
    for (var i = 1; i < 7; i++) {
      final room = plan.room(i);
      final painter = RoomPainter(room.blueprint, _seed);
      final image = painter.paint();
      if (best == null || painter.lights.length > best.lights.length) {
        best = painter;
        _image?.dispose();
        _image = image;
      } else {
        image.dispose();
      }
    }
    return DungeonScene._(
      _image!,
      best!.lights,
      Color(best.look.ambient),
      Color(best.look.light),
    );
  }

  static ui.Image? _image;
  static const _seed = 7741;
}

/// Paints [scene] to cover the screen, drifting slowly, with flickering
/// torchlight and the dungeon's darkness.
class DungeonScenePainter extends CustomPainter {
  DungeonScenePainter(this.scene, this.time) : super(repaint: time);

  final DungeonScene scene;
  final ValueNotifier<double> time;

  static final _blit = Paint()..filterQuality = FilterQuality.none;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final img = scene.image;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    // Whole art pixels, at least as big as in the dungeon, a bit wider than
    // the screen so it can drift.
    // The game's own camera: about 6.5 tiles of screen height.
    final game = ((size.height / 205).clamp(1.8, 5.0) * 2).roundToDouble();
    final cover = math.max(size.width * 1.12 / iw, size.height / ih);
    final k = math.max(game, cover.ceilToDouble());
    final spareX = iw * k - size.width, spareY = ih * k - size.height;
    final dx = -(spareX * (.5 + .5 * math.sin(t * .035))).roundToDouble();
    final dy = -(spareY * .5).roundToDouble();
    canvas.save();
    canvas.translate(dx, dy);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, iw, ih),
      Rect.fromLTWH(0, 0, iw * k, ih * k),
      _blit,
    );
    // Darkness with holes where the torches burn.
    final room = Rect.fromLTWH(0, 0, iw * k, ih * k);
    canvas.saveLayer(room, Paint());
    canvas.drawRect(room, Paint()..color = scene.ambient);
    for (final (i, l) in scene.lights.indexed) {
      final flicker =
          1 + .06 * math.sin(t * 7 + i * 1.7) * math.sin(t * 3.1 + i);
      final at = l.at * k, r = l.radius * k * flicker;
      canvas.drawCircle(
        at,
        r,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = ui.Gradient.radial(at, r, const [
            Color(0xE0000000),
            Color(0x00000000),
          ]),
      );
    }
    canvas.restore();
    // Warm glow around each flame.
    for (final (i, l) in scene.lights.indexed) {
      if (!l.torch) continue;
      final flicker = .8 + .2 * math.sin(t * 9 + i * 2.3);
      final at = l.at * k, r = 26 * k * flicker;
      canvas.drawCircle(
        at,
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(at, r, [
            scene.light.withValues(alpha: .28),
            scene.light.withValues(alpha: 0),
          ]),
      );
    }
    canvas.restore();
    // Dim the middle a little so the boards read, darker towards the edges.
    final full = Offset.zero & size;
    canvas.drawRect(full, Paint()..color = const Color(0x40000000));
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.radial(
          full.center,
          full.longestSide * .65,
          const [Color(0x00000000), Color(0xC0000000)],
          const [.45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(DungeonScenePainter old) => old.scene != scene;
}

/// Shared clock for animated pixel scenes in the menus (seconds).
final menuClock = _MenuClock();

class _MenuClock extends ValueNotifier<double> {
  _MenuClock() : super(0);
  final _watch = Stopwatch()..start();
  int _users = 0;
  Ticker? _ticker;

  void attach(TickerProvider vsync) {
    if (_users++ == 0) {
      _ticker = vsync.createTicker(
        (_) => value = _watch.elapsedMicroseconds / 1e6,
      )..start();
    }
  }

  void detach() {
    if (--_users == 0) {
      _ticker?.dispose();
      _ticker = null;
    }
  }
}

/// The dungeon entrance on the home screen, built from the game's own wall,
/// floor and door sprites with two burning wall torches. When [open] the
/// door swings open onto warm light. Needs [GameArt] to be loaded.
class DungeonGatePainter extends CustomPainter {
  DungeonGatePainter({required this.open, required this.time, this.seed = 9})
    : super(repaint: time);

  final bool open;
  final ValueListenable<double> time;
  final int seed;

  static final _blit = Paint()..filterQuality = FilterQuality.none;
  static final _solid = Paint()..isAntiAlias = false;

  @override
  void paint(Canvas canvas, Size size) {
    if (!GameArt.ready || size.isEmpty) return;
    // Whole art pixels: about 66 of them from floor to ceiling.
    final k = (size.height / 66).floorToDouble().clamp(2.0, 6.0);
    final w = (size.width / k).ceil(), h = (size.height / k).ceil();
    final rec = ui.PictureRecorder();
    _scene(Canvas(rec), w.toDouble(), h.toDouble(), time.value);
    final pic = rec.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Rect.fromLTWH(
        (size.width - w * k) / 2,
        size.height - h * k,
        w * k,
        h * k,
      ),
      _blit,
    );
    img.dispose();
  }

  void _sprite(Canvas c, String name, double x, double y) {
    final s = GameArt.still(name);
    if (s == null) return;
    s.render(c, position: Vector2(x, y));
  }

  void _scene(Canvas c, double w, double h, double t) {
    final floorY = h - 12;
    final cx = (w / 2).floorToDouble();
    // Floor.
    var i = 0;
    for (var x = 0.0; x < w; x += 16) {
      _sprite(c, 'floor_${1 + (i++ * 5 + seed) % 8}', x, floorY);
    }
    // Wall: a cap row on top, then plain blocks with the odd hole.
    final wallTop = floorY - 64;
    for (var x = 0.0; x < w; x += 16) {
      for (var y = wallTop; y < floorY; y += 16) {
        final odd = ((x ~/ 16) * 7 + (y ~/ 16) * 3 + seed) % 11 == 0;
        _sprite(c, odd ? 'wall_hole_1' : 'wall_mid', x, y);
      }
      for (var y = wallTop - 16; y > -16; y -= 16) {
        _sprite(c, 'wall_top_mid', x, y);
      }
    }
    // Banners either side.
    for (final side in [-1, 1]) {
      final bx = cx + side * 52 - 8;
      if (bx > 0 && bx + 16 < w) _sprite(c, 'wall_banner_red', bx, wallTop + 8);
    }
    // The door: frame and leaf.
    final doorY = floorY - 32;
    if (open) {
      c.drawRect(
        Rect.fromLTWH(cx - 16, doorY, 32, 32),
        _solid..color = const Color(0xFF120804),
      );
    }
    _sprite(c, open ? 'doors_leaf_open' : 'doors_leaf_closed', cx - 16, doorY);
    _sprite(c, 'doors_frame_left', cx - 32, doorY);
    _sprite(c, 'doors_frame_right', cx + 16, doorY);
    _sprite(c, 'doors_frame_top', cx - 16, doorY - 16);
    // Torches.
    final torches = [Offset(cx - 30, doorY + 2), Offset(cx + 23, doorY + 2)];
    for (final at in torches) {
      c.drawImage(GameArt.prop('torch'), at, _solid);
    }
    // Darkness with holes burnt in by the flames (and the open door).
    final all = Rect.fromLTWH(0, 0, w, h);
    c.saveLayer(all, Paint());
    c.drawRect(all, Paint()..color = const Color(0xC4060410));
    void hole(Offset at, double r) => c.drawCircle(
      at,
      r,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = ui.Gradient.radial(at, r, const [
          Color(0xF0000000),
          Color(0x00000000),
        ]),
    );
    for (final (n, at) in torches.indexed) {
      final f = 1 + .07 * math.sin(t * 7 + n * 1.7) * math.sin(t * 3.1 + n);
      hole(at + const Offset(3.5, 0), 44 * f);
    }
    if (open) hole(Offset(cx, floorY - 12), 46);
    c.restore();
    // Warm light on top, and the flames themselves.
    void glow(Offset at, double r, double a) => c.drawCircle(
      at,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(at, r, [
          const Color(0xFFFF9A40).withValues(alpha: a),
          const Color(0x00FF9A40),
        ]),
    );
    for (final (n, at) in torches.indexed) {
      glow(
        at + const Offset(3.5, 0),
        16 * (.85 + .15 * math.sin(t * 9 + n)),
        .4,
      );
      _flame(c, at + const Offset(3.5, 1), t, n);
    }
    if (open) glow(Offset(cx, floorY - 14), 26, .45);
  }

  void _flame(Canvas c, Offset at, double t, int i) {
    final n = (t * 10 + i * 3).floor() % 4;
    final lean = const [0.0, 1.0, 0.0, -1.0][n];
    final tall = const [5.0, 6.0, 4.0, 5.0][n];
    c.drawRect(
      Rect.fromLTWH(at.dx - 2, at.dy - 3, 4, 4),
      _solid..color = const Color(0xFFFF8A2A),
    );
    c.drawRect(
      Rect.fromLTWH(at.dx - 1 + lean, at.dy - tall, 2, tall - 2),
      _solid..color = const Color(0xFFFFB040),
    );
    c.drawRect(
      Rect.fromLTWH(at.dx - 1, at.dy - 2, 2, 2),
      _solid..color = const Color(0xFFFFF4C0),
    );
  }

  @override
  bool shouldRepaint(DungeonGatePainter old) => old.open != open;
}
