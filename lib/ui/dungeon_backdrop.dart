import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../game/art/game_art.dart';
import '../game/generation/dungeon_generator.dart';
import '../game/world/room_painter.dart';
import 'skin.dart';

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
  DungeonScenePainter(this.scene, this.time, {this.skin = kStoneSkin})
    : super(repaint: time);

  final DungeonScene scene;
  final ValueNotifier<double> time;

  /// The menu skin recolours the stone: warm oak, pale marble, icy frost.
  final UiSkin skin;

  static final _blit = Paint()..filterQuality = FilterQuality.none;

  /// Pan speed in screen pixels per second, and the rest at either end.
  static const _speed = 9.0, _rest = 4.0;

  /// Where the slow pan is after [t] seconds, 0 to 1. Constant speed with a
  /// still pause at each end: a sine slowed to a crawl near its turns and,
  /// snapped to whole pixels, stuttered.
  static double panAt(double t, double spare) {
    if (spare <= 0) return 0;
    final travel = spare / _speed;
    final cycle = 2 * (travel + _rest);
    final u = t % cycle;
    if (u < _rest) return 0;
    if (u < _rest + travel) return (u - _rest) / travel;
    if (u < 2 * _rest + travel) return 1;
    return 1 - (u - 2 * _rest - travel) / travel;
  }

  static List<double> _matrix(double sat, List<double> mul, double add) {
    const lr = .2126, lg = .7152, lb = .0722;
    List<double> row(int i) => [
      (lr * (1 - sat) + (i == 0 ? sat : 0)) * mul[i],
      (lg * (1 - sat) + (i == 1 ? sat : 0)) * mul[i],
      (lb * (1 - sat) + (i == 2 ? sat : 0)) * mul[i],
      0,
      add,
    ];
    return [...row(0), ...row(1), ...row(2), 0, 0, 0, 1, 0];
  }

  /// Colour grading of the stone for each skin (none for dungeon stone).
  static ColorFilter? filterFor(UiSkin skin) => switch (skin.id) {
    'wood' => ColorFilter.matrix(_matrix(.5, const [1.12, .9, .66], 4)),
    'marble' => ColorFilter.matrix(_matrix(.2, const [1.3, 1.25, 1.12], 34)),
    'frost' => ColorFilter.matrix(_matrix(.45, const [.82, .98, 1.25], 6)),
    _ => null,
  };

  /// The darkness over the room, in the skin's mood.
  Color _ambient() => switch (skin.id) {
    'wood' => scene.ambient.withValues(red: .09, green: .05, blue: .02),
    'marble' => Color.fromARGB(
      (scene.ambient.a * 255 * .55).round(),
      0x2E,
      0x27,
      0x1D,
    ),
    'frost' => scene.ambient.withValues(red: .02, green: .05, blue: .12),
    _ => scene.ambient,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final light = skin.id == 'stone' ? scene.light : skin.glow;
    final img = scene.image;
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    // Whole art pixels, at least as big as in the dungeon, a bit wider than
    // the screen so it can drift.
    // The game's own camera: about 6.5 tiles of screen height.
    final game = ((size.height / 205).clamp(1.8, 5.0) * 2).roundToDouble();
    final cover = math.max(size.width * 1.12 / iw, size.height / ih);
    final k = math.max(game, cover.ceilToDouble());
    final spareX = iw * k - size.width, spareY = ih * k - size.height;
    // Snap to device pixels (not logical ones) so the pan stays smooth.
    final dpr =
        ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1;
    double snap(double v) => (v * dpr).roundToDouble() / dpr;
    final dx = -snap(spareX * panAt(t, spareX));
    final dy = -snap(spareY * .5);
    canvas.save();
    canvas.translate(dx, dy);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, iw, ih),
      Rect.fromLTWH(0, 0, iw * k, ih * k),
      _blit..colorFilter = filterFor(skin),
    );
    // Darkness with holes where the torches burn.
    final room = Rect.fromLTWH(0, 0, iw * k, ih * k);
    canvas.saveLayer(room, Paint());
    canvas.drawRect(room, Paint()..color = _ambient());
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
            light.withValues(alpha: .28),
            light.withValues(alpha: 0),
          ]),
      );
    }
    canvas.restore();
    // Dim the middle a little so the boards read, darker towards the edges.
    final full = Offset.zero & size;
    final pale = skin.isLight;
    canvas.drawRect(
      full,
      Paint()..color = Color(pale ? 0x20000000 : 0x40000000),
    );
    canvas.drawRect(
      full,
      Paint()
        ..shader = ui.Gradient.radial(
          full.center,
          full.longestSide * .65,
          [const Color(0x00000000), Color(pale ? 0x90000000 : 0xC0000000)],
          const [.45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(DungeonScenePainter old) =>
      old.scene != scene || old.skin != skin;
}

/// Shared clock for animated pixel scenes in the menus (seconds).
final menuClock = _MenuClock();

class _MenuClock extends ValueNotifier<double> {
  _MenuClock() : super(0);
  final _watch = Stopwatch()..start();
  int _users = 0;
  Ticker? _ticker;

  /// [vsync] is not used for the ticker: a ticker borrowed from the first
  /// screen was muted (or went away) with that screen while others still
  /// drew with this clock, freezing them.
  void attach(TickerProvider vsync) {
    if (_users++ == 0) {
      _ticker = Ticker(
        (_) => value = _watch.elapsedMicroseconds / 1e6,
        debugLabel: 'menuClock',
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
