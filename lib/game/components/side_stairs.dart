import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../generation/seeded_random.dart';

/// The way down to a side room: a carved stone stairwell that opens in the
/// floor once the room is cleared, flanked by braziers, with runes that
/// pulse and cold light and motes rising from the dark below.
///
/// Drawn in the dungeon's own pixel grid (2 world units per art pixel).
class SideStairs extends PositionComponent with HasGameReference<ApeironGame> {
  SideStairs({required Vector2 at, required this.onTouch})
    : super(
        position: at,
        size: Vector2(_w * _px, _h * _px),
        anchor: Anchor.center,
        priority: -300,
      );

  final void Function() onTouch;

  /// Art size in pixels, and world units per art pixel.
  static const _w = 34, _h = 30;
  static const _px = 2.0;

  static const _rune = Color(0xFF6FD3FF);
  static const _runeDim = Color(0xFF1E4E6A);

  double _t = 0;
  bool _used = false;

  /// Waiting for the player's answer to "go down?".
  bool _asking = false;

  /// Cleared when the player says no; set again once they step off.
  bool _armed = true;
  late final _StairLight _light = _StairLight(this);

  /// 0 to 1 while the stairwell grinds open.
  double get opening => math.min(1, _t / .8);

  @override
  void onMount() {
    super.onMount();
    parent?.add(_light);
    game.fx.burst(position, 0xFF8A7A66, count: 14);
  }

  @override
  void onRemove() {
    _light.removeFromParent();
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_used || _asking || opening < 1 || game.player.isDead) return;
    // Step onto the top stair.
    final d = game.player.position - position;
    final onStair = d.x.abs() < 15 && d.y.abs() < 14;
    if (!onStair) {
      _armed = true;
      return;
    }
    if (!_armed) return;
    final asked = game.askSideRoom();
    if (asked == null) return _go();
    _asking = true;
    asked.then((yes) {
      _asking = false;
      if (!isMounted || _used) return;
      yes ? _go() : _armed = false;
    });
  }

  void _go() {
    _used = true;
    removeFromParent();
    onTouch();
  }

  final _p = Paint()..isAntiAlias = false;

  void _px1(Canvas c, num x, num y, num w, num h, int color) {
    _p.color = Color(color);
    c.drawRect(Rect.fromLTWH(x * _px, y * _px, w * _px, h * _px), _p);
  }

  @override
  void render(Canvas canvas) {
    final open = opening;
    // Shadow under the slab.
    _px1(canvas, 2, 3, _w - 2, _h - 2, 0x66000000);

    // Stone surround, block by block.
    const fx = 3, fy = 2, fw = 28, fh = 24;
    _px1(canvas, fx - 1, fy - 1, fw + 2, fh + 2, 0xFF0C0A0A);
    final r = SeededRandom(91);
    for (var y = fy; y < fy + fh; y += 4) {
      var x = fx - (((y - fy) ~/ 4).isOdd ? 3 : 0);
      while (x < fx + fw) {
        final w = 5 + r.nextInt(3);
        final x0 = math.max(x, fx), x1 = math.min(x + w, fx + fw);
        if (x1 > x0) {
          final tone = r.nextInt(3);
          _px1(
            canvas,
            x0,
            y,
            x1 - x0,
            4,
            [0xFF5A524C, 0xFF4E4741, 0xFF625A52][tone],
          );
          _px1(canvas, x0, y, x1 - x0, 1, 0xFF7A7068);
          _px1(canvas, x0, y + 3, x1 - x0, 1, 0xFF38322E);
          _px1(canvas, x1 - 1, y, 1, 4, 0xFF2C2724);
        }
        x += w;
      }
    }

    // The opening and the stairs going down into the dark.
    const ox = 8, oy = 7, ow = 18, oh = 16;
    _px1(canvas, ox - 1, oy - 1, ow + 2, oh + 2, 0xFF0A0808);
    _px1(canvas, ox, oy, ow, oh, 0xFF030204);
    // Slab sliding aside as it opens.
    final slide = ((1 - open) * ow).round();
    const steps = [0xFF6A625A, 0xFF4E4842, 0xFF38332F, 0xFF25211F, 0xFF161312];
    for (var i = 0; i < steps.length; i++) {
      final inset = i;
      final y = oy + i * 3;
      _px1(canvas, ox + inset, y, ow - inset * 2, 2, steps[i]);
      _px1(canvas, ox + inset, y + 2, ow - inset * 2, 1, 0xFF0A0808);
    }
    if (slide > 0) {
      _px1(canvas, ox + ow - slide, oy, slide, oh, 0xFF57504A);
      _px1(canvas, ox + ow - slide, oy, 1, oh, 0xFF2C2724);
    }

    // Runes along the lintel, pulsing in turn.
    for (var i = 0; i < 5; i++) {
      final glow = .5 + .5 * math.sin(_t * 2.4 - i * .9);
      final on = open >= 1 && glow > .45;
      final x = ox + 1 + i * 4, y = fy + 1;
      final col = on ? _rune.toARGB32() : _runeDim.toARGB32();
      // A different little glyph each.
      switch (i % 3) {
        case 0:
          _px1(canvas, x, y, 1, 3, col);
          _px1(canvas, x + 1, y + 1, 1, 1, col);
        case 1:
          _px1(canvas, x, y, 2, 1, col);
          _px1(canvas, x + 1, y + 1, 1, 2, col);
        case 2:
          _px1(canvas, x, y + 2, 2, 1, col);
          _px1(canvas, x, y, 1, 2, col);
      }
    }

    // Braziers on both sides.
    for (final bx in [0, _w - 5]) {
      _px1(canvas, bx + 1, 18, 3, 8, 0xFF2A2422);
      _px1(canvas, bx + 1, 18, 1, 8, 0xFF4A3E38);
      _px1(canvas, bx, 16, 5, 3, 0xFF6E5A3A);
      _px1(canvas, bx, 16, 5, 1, 0xFFA88C54);
      _px1(canvas, bx, 25, 5, 2, 0xFF1A1514);
      if (open < .3) continue;
      // Flame: three frames, each brazier on its own beat.
      final f = ((_t * 9 + bx) % 3).floor();
      _px1(canvas, bx + 1, 14 - f % 2, 3, 2 + f % 2, 0xFFFF7A1A);
      _px1(canvas, bx + 2, 12 - f, 1, 3 + f, 0xFFFFB13A);
      _px1(canvas, bx + 2, 15, 1, 1, 0xFFFFF0A0);
    }

    // Motes rising out of the stairwell.
    if (open >= 1) {
      for (var i = 0; i < 6; i++) {
        final life = (_t * .7 + i / 6) % 1;
        final x = ox + 3 + ((i * 7 + (life * 4).floor()) % (ow - 6));
        final y = oy + oh - 2 - life * 22;
        final a = (math.sin(life * math.pi) * 230).round();
        _px1(canvas, x, y.floor(), 1, 1, (a << 24) | 0x9FE6FF);
      }
    }
  }
}

/// The stairwell's light, drawn above the room's darkness.
class _StairLight extends Component with HasGameReference<ApeironGame> {
  _StairLight(this.stairs) : super(priority: 50001);
  final SideStairs stairs;

  static final _glow = Paint()..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    if (!stairs.isMounted) return;
    final t = stairs._t, open = stairs.opening;
    final c = stairs.position.toOffset();
    void shine(Offset at, double r, Color color) {
      _glow.shader = Gradient.radial(at, r, [color, color.withAlpha(0)]);
      canvas.drawCircle(at, r, _glow);
    }

    final pulse = .8 + .2 * math.sin(t * 2.4);
    shine(
      c + const Offset(0, 6),
      34 * open,
      SideStairs._rune.withValues(alpha: .32 * pulse * open),
    );
    if (open < .3) return;
    for (final dx in [-29.0, 29.0]) {
      final flick = .85 + .15 * math.sin(t * 11 + dx);
      shine(
        c + Offset(dx, -4),
        26 * flick,
        const Color(0xFFFF8A2A).withValues(alpha: .3),
      );
    }
  }
}
