import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../generation/room_blueprint.dart';
import '../generation/room_templates.dart';
import 'room_painter.dart';

/// Artwork is 16 px per tile, the world uses 32 units.
const _s = ApeironGame.tileSize / RoomPainter.t;

/// Draws the active room: baked floor and walls, the exit door, moving
/// liquid, plus separate depth-sorted components for tall props.
class RoomView extends Component with HasGameReference<ApeironGame> {
  RoomView(this.bp, int seed) : super(priority: -1000) {
    if (!GameArt.ready) {
      parts = [this];
      return;
    }
    final painter = RoomPainter(bp, seed);
    look = painter.look;
    _base = painter.paint();
    lights = painter.lights;
    parts = [this, RoomLighting(this), ..._props()];
    _pits = [
      for (var y = 0; y < bp.rows; y++)
        for (var x = 0; x < bp.cols; x++)
          if (bp.at(x, y) == '~') (x, y),
    ];
  }

  final RoomBlueprint bp;
  late ThemeLook look = ThemeLook.of(bp.theme, bp.palette);
  Image? _base;
  List<RoomLight> lights = const [];
  List<(int, int)> _pits = const [];
  double _t = 0;

  /// Everything the game has to add to (and later remove from) the world.
  late final List<Component> parts;

  static final _paint = Paint();

  Iterable<Component> _props() sync* {
    for (var y = 0; y < bp.rows; y++) {
      for (var x = 0; x < bp.cols; x++) {
        final h = (x * 31 + y * 17 + bp.index * 7) % 5;
        final name = switch (bp.at(x, y)) {
          'P' => 'pillar',
          'S' => 'statue',
          'b' => 'shelf',
          't' => 'tomb',
          'c' => h < 2 ? 'barrel' : (h < 4 ? 'crate' : 'urn'),
          _ => null,
        };
        if (name != null) yield Prop(name, x, y);
      }
    }
    for (final kind in const ['^']) {
      final tiles = [
        for (var y = 0; y < bp.rows; y++)
          for (var x = 0; x < bp.cols; x++)
            if (bp.at(x, y) == kind) TilePos(x, y),
      ];
      if (tiles.isNotEmpty) yield SpikeField(tiles, bp.index);
    }
  }

  @override
  void update(double dt) => _t += dt;

  @override
  void onRemove() {
    _base?.dispose();
    _base = null;
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    final base = _base;
    if (base == null) {
      _paint.color = const Color(0xFF302A23);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, game.room.width, game.room.height),
        _paint,
      );
      return;
    }
    final view = game.camera.visibleWorldRect;
    final src = Rect.fromLTRB(
      (view.left / _s).floorToDouble().clamp(0, base.width.toDouble()),
      (view.top / _s).floorToDouble().clamp(0, base.height.toDouble()),
      (view.right / _s).ceilToDouble().clamp(0, base.width.toDouble()),
      (view.bottom / _s).ceilToDouble().clamp(0, base.height.toDouble()),
    );
    if (src.isEmpty) return;
    canvas.drawImageRect(
      base,
      src,
      Rect.fromLTRB(
        src.left * _s,
        src.top * _s,
        src.right * _s,
        src.bottom * _s,
      ),
      GameArt.pixelPaint,
    );
    _drawLiquid(canvas, view);
    _drawDoor(canvas);
  }

  /// Glints drifting over water, lava or the void.
  void _drawLiquid(Canvas canvas, Rect view) {
    for (final (x, y) in _pits) {
      final px = x * 32.0, py = y * 32.0;
      if (!view.overlaps(Rect.fromLTWH(px, py, 32, 32))) continue;
      final k = x * 1.7 + y * 2.9;
      final f = (_t * 0.35 + k) % 1;
      _paint.color = Color(look.pitLight)
          .withAlpha((120 * math.sin(f * math.pi)).round());
      canvas.drawRect(
        Rect.fromLTWH(px + 4 + f * 14, py + 14 + (k * 7) % 12, 10, 2),
        _paint,
      );
    }
  }

  void _drawDoor(Canvas canvas) {
    final exit = game.room.exit;
    if (exit == Rect.zero) return;
    final open = !game.room.doorsLocked;
    final at = Rect.fromLTWH(exit.left, exit.top - 32, 64, 64);
    if (open) {
      _paint.color = const Color(0xFF050404);
      canvas.drawRect(at.deflate(6), _paint);
    }
    final leaf = GameArt.still(open ? 'doors_leaf_open' : 'doors_leaf_closed')!;
    canvas.drawImageRect(leaf.image, leaf.src, at, GameArt.pixelPaint);
    if (!open) return;
    // Daylight and a bobbing arrow invite the hero out.
    final bob = math.sin(_t * 5) * 4;
    final x = exit.center.dx, y = exit.bottom + 34 + bob;
    _paint.color = const Color(0xFFFFE08A);
    canvas.drawPath(
      Path()
        ..moveTo(x, y - 12)
        ..lineTo(x + 11, y)
        ..lineTo(x + 4, y)
        ..lineTo(x + 4, y + 10)
        ..lineTo(x - 4, y + 10)
        ..lineTo(x - 4, y)
        ..lineTo(x - 11, y)
        ..close(),
      _paint,
    );
  }
}

/// A solid prop, depth-sorted with the characters by its base line.
class Prop extends Component with HasGameReference<ApeironGame> {
  Prop(String name, int x, int y)
    : image = name == 'crate'
          ? GameArt.still('crate')!.image
          : GameArt.prop(name),
      super(priority: (y * 32 + 24)) {
    final w = image.width * _s, h = image.height * _s;
    _dst = Rect.fromLTWH(x * 32 + 16 - w / 2, y * 32 + 31 - h, w, h);
    _src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  }

  final Image image;
  late final Rect _dst;
  late final Rect _src;

  @override
  void render(Canvas canvas) {
    if (!game.camera.visibleWorldRect.overlaps(_dst)) return;
    // See-through while the hero stands behind it.
    final p = game.player.position;
    final hidden =
        p.y < _dst.bottom - 24 &&
        _dst.inflate(6).contains(Offset(p.x, p.y + 6));
    final paint = GameArt.pixelPaint;
    if (hidden) paint.color = const Color(0x80FFFFFF);
    canvas.drawImageRect(image, _src, _dst, paint);
  }
}

/// Spike trap: hidden, then the tips show as a warning, then it stabs
/// everyone standing on it, heroes and monsters alike.
class SpikeField extends Component with HasGameReference<ApeironGame> {
  SpikeField(this.tiles, this.roomIndex) : super(priority: -900);

  final List<TilePos> tiles;
  final int roomIndex;
  static const _period = 2.8, _warn = 1.7, _up = 2.05;
  double _t = 0;
  bool _struck = false;

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _period) {
      _t -= _period;
      _struck = false;
    }
    if (_t < _up || _struck) return;
    _struck = true;
    bool on(Vector2 p) =>
        tiles.any((s) => s.x == p.x ~/ 32 && s.y == (p.y + 6) ~/ 32);
    // Each client only judges its own hero; the host judges monsters.
    if (on(game.player.position)) game.player.takeDamage(14 + roomIndex);
    if (game.isGuest) return;
    for (final e in game.enemies.toList()) {
      if (!e.isBoss && on(e.position)) {
        game.strike(e, 18 + roomIndex * 4, heavy: true);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final frames = GameArt.frames('floor_spikes_anim')!;
    final i = _t < _warn
        ? 0
        : _t < _up
        ? 1
        : _t < _up + 0.45
        ? frames.length - 1
        : 2;
    final s = frames[i];
    for (final p in tiles) {
      canvas.drawImageRect(
        s.image,
        s.src,
        Rect.fromLTWH(p.x * 32, p.y * 32, 32, 32),
        GameArt.pixelPaint,
      );
    }
  }
}

/// Darkness with holes burnt in by the lights, flickering flames and drifting
/// dust, drawn above the characters.
class RoomLighting extends Component with HasGameReference<ApeironGame> {
  RoomLighting(this.room) : super(priority: 50000) {
    _map = _bake();
  }

  final RoomView room;
  Image? _map;
  double _t = 0;
  static final _paint = Paint()..filterQuality = FilterQuality.low;
  static final _glow = Paint()
    ..blendMode = BlendMode.plus
    ..filterQuality = FilterQuality.low;
  static final _flame = Paint()..isAntiAlias = false;

  /// Low-resolution darkness map (quarter of the artwork size).
  Image _bake() {
    final w = room.bp.cols * 4, h = room.bp.rows * 4;
    final rec = PictureRecorder();
    final c = Canvas(rec);
    c.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = Color(room.look.ambient),
    );
    for (final l in room.lights) {
      final at = l.at / 4, r = l.radius / 4;
      c.drawCircle(
        at,
        r,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = Gradient.radial(at, r, const [
            Color(0xE0000000),
            Color(0x00000000),
          ]),
      );
    }
    final picture = rec.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    return image;
  }

  @override
  void update(double dt) => _t += dt;

  @override
  void onRemove() {
    _map?.dispose();
    _map = null;
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    final map = _map;
    if (map == null) return;
    final view = game.camera.visibleWorldRect;
    canvas.drawImageRect(
      map,
      Rect.fromLTWH(0, 0, map.width.toDouble(), map.height.toDouble()),
      Rect.fromLTWH(0, 0, map.width * 8, map.height * 8),
      _paint,
    );
    final glow = GameArt.prop('glow');
    void shine(Offset at, double r, int color, int alpha) {
      _glow.color = Color(color).withAlpha(alpha);
      _glow.colorFilter = null;
      canvas.drawImageRect(
        glow,
        const Rect.fromLTWH(0, 0, 64, 64),
        Rect.fromCircle(center: at, radius: r),
        _glow..colorFilter = _tint(color),
      );
    }

    final hero = game.player.position;
    shine(Offset(hero.x, hero.y), 105, 0xFFE8C898, 34);
    for (final (i, l) in room.lights.indexed) {
      final at = l.at * _s;
      if (!view.inflate(80).contains(at)) continue;
      final flicker =
          0.85 +
          0.1 * math.sin(_t * 9 + i * 2.3) +
          0.05 * math.sin(_t * 23 + i);
      shine(
        at,
        l.radius * _s * 0.72 * flicker,
        room.look.light,
        l.torch ? 78 : 46,
      );
      if (l.torch) _drawFlame(canvas, at, i);
    }
    // Dust, spores, arcane motes or embers.
    _flame.color = Color(room.look.mote);
    final rising = room.bp.theme == RoomTheme.forge;
    for (var i = 0; i < 22; i++) {
      final k = i * 97.3;
      final x = (k * 3.1 + math.sin(_t * 0.4 + i) * 22) % view.width;
      final y =
          (k * 5.7 + _t * (rising ? -26 : -6) * (1 + i % 3 * .5)) % view.height;
      final size = 1.5 + i % 3 * 0.7;
      canvas.drawRect(
        Rect.fromLTWH(view.left + x, view.top + y, size, size),
        _flame,
      );
    }
  }

  static final _tints = <int, ColorFilter>{};
  static ColorFilter _tint(int c) =>
      _tints[c] ??= ColorFilter.mode(Color(c), BlendMode.modulate);

  void _drawFlame(Canvas canvas, Offset at, int i) {
    final n = (_t * 10 + i * 3).floor() % 4;
    final lean = const [0.0, 2.0, 0.0, -2.0][n];
    final tall = const [10.0, 12.0, 9.0, 11.0][n];
    _flame.color = Color(room.look.light);
    canvas.drawRect(Rect.fromLTWH(at.dx - 4, at.dy - 6, 8, 8), _flame);
    canvas.drawRect(
      Rect.fromLTWH(at.dx - 2 + lean, at.dy - tall, 4, tall - 4),
      _flame,
    );
    _flame.color = const Color(0xFFFFF4C0);
    canvas.drawRect(Rect.fromLTWH(at.dx - 2, at.dy - 4, 4, 5), _flame);
  }
}
