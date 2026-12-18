import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../ui/fonts.dart';
import '../apeiron_game.dart';
import '../art/sfx.dart';
import '../combat/enemy_types.dart';

class _Particle {
  double x = 0, y = 0, vx = 0, vy = 0, life = 0, max = 1, size = 2;
  double gravity = 0;
  int color = 0;
}

class _Ring {
  _Ring(this.at, this.from, this.to, this.max, this.color, this.width);
  final Offset at;
  final double from, to, max, width;
  final int color;
  double t = 0;
}

class _Slash {
  _Slash(this.at, this.angle, this.reach, this.halfArc, this.color, this.flip);
  final Offset at;
  final double angle, reach, halfArc;
  final int color;
  final bool flip;
  double t = 0;
  static const life = 0.16;
}

class _Text {
  _Text(this.painter, this.x, this.y);
  final TextPainter painter;
  double x, y, t = 0;
}

/// All short-lived combat visuals, drawn by a single component so that a busy
/// fight does not flood the component tree.
class Fx extends Component {
  Fx() : super(priority: 100000);

  static const _maxParticles = 260;
  final _live = <_Particle>[];
  final _pool = <_Particle>[];
  final _rings = <_Ring>[];
  final _slashes = <_Slash>[];
  final _texts = <_Text>[];
  final _paint = Paint();
  final _stroke = Paint()..style = PaintingStyle.stroke;
  final _rng = math.Random(7); // cosmetic only, never gameplay
  static final _textCache = <String, TextPainter>{};

  void clear() {
    _pool.addAll(_live);
    _live.clear();
    _rings.clear();
    _slashes.clear();
    _texts.clear();
  }

  /// Sparks flying out of [at]; with [angle] they spray in that direction.
  void burst(
    Vector2 at,
    int color, {
    int count = 8,
    double speed = 110,
    double size = 3,
    double life = 0.35,
    double gravity = 0,
    double? angle,
    double spread = 0.7,
  }) {
    for (var i = 0; i < count && _live.length < _maxParticles; i++) {
      final a = angle == null
          ? _rng.nextDouble() * math.pi * 2
          : angle + (_rng.nextDouble() * 2 - 1) * spread;
      final v = speed * (0.35 + _rng.nextDouble() * 0.65);
      final p = _pool.isEmpty ? _Particle() : _pool.removeLast();
      _live.add(
        p
          ..x = at.x
          ..y = at.y
          ..vx = math.cos(a) * v
          ..vy = math.sin(a) * v
          ..life = 0
          ..max = life * (0.6 + _rng.nextDouble() * 0.4)
          ..size = size * (0.6 + _rng.nextDouble() * 0.6)
          ..gravity = gravity
          ..color = color,
      );
    }
  }

  void ring(
    Vector2 at,
    double to,
    int color, {
    double from = 4,
    double life = 0.35,
    double width = 5,
  }) => _rings.add(_Ring(Offset(at.x, at.y), from, to, life, color, width));

  /// A crackling line of sparks between two points.
  void bolt(Vector2 from, Vector2 to, int color) {
    for (var i = 0; i <= 7; i++) {
      final p = from + (to - from) * (i / 7);
      burst(
        p + Vector2(0, i.isEven ? -5 : 5),
        color,
        count: 2,
        speed: 25,
        size: 4,
        life: 0.25,
      );
    }
  }

  void slash(
    Vector2 at,
    double angle,
    double reach,
    double halfArc,
    int color, {
    bool flip = false,
  }) => _slashes.add(
    _Slash(Offset(at.x, at.y), angle, reach, halfArc, color, flip),
  );

  void text(Vector2 at, String s, int color, {double size = 11}) {
    if (_texts.length > 24) _texts.removeAt(0);
    if (_textCache.length > 400) _textCache.clear();
    final painter = _textCache['$s|$color|$size'] ??= TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: Color(color),
          fontSize: size,
          fontFamily: UiFont.pixel,
          fontWeight: FontWeight.w700,
          fontVariations: UiFont.pixelWeight(FontWeight.w700),
          shadows: const [
            Shadow(offset: Offset(1, 1), color: Color(0xFF000000)),
            Shadow(offset: Offset(-1, 0), color: Color(0xFF000000)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _texts.add(
      _Text(
        painter,
        at.x - painter.width / 2 + _rng.nextDouble() * 12 - 6,
        at.y - 34,
      ),
    );
  }

  /// Fire/arcane explosion.
  void explosion(Vector2 at, double radius, int hot, int cool) {
    ring(at, radius, hot, life: 0.3, width: 8);
    ring(at, radius * 0.7, cool, life: 0.4, width: 4);
    burst(at, hot, count: 16, speed: radius * 4, size: 5, life: 0.4);
    burst(at, cool, count: 14, speed: radius * 2.6, size: 6, life: 0.6);
    burst(
      at,
      0xFF3A3230,
      count: 8,
      speed: radius,
      size: 7,
      life: 0.8,
      gravity: -60,
    );
  }

  @override
  void update(double dt) {
    for (var i = _live.length - 1; i >= 0; i--) {
      final p = _live[i];
      p.life += dt;
      if (p.life >= p.max) {
        _live[i] = _live.last;
        _live.removeLast();
        _pool.add(p);
        continue;
      }
      p.vy += p.gravity * dt;
      p.vx *= 1 - 3 * dt;
      p.vy *= 1 - 3 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }
    for (final r in _rings) {
      r.t += dt;
    }
    _rings.removeWhere((r) => r.t >= r.max);
    for (final s in _slashes) {
      s.t += dt;
    }
    _slashes.removeWhere((s) => s.t >= _Slash.life);
    for (final t in _texts) {
      t.t += dt;
      t.y -= 38 * dt * (1 - t.t);
    }
    _texts.removeWhere((t) => t.t >= 0.7);
  }

  @override
  void render(Canvas canvas) {
    for (final r in _rings) {
      final f = r.t / r.max, e = 1 - (1 - f) * (1 - f);
      _stroke
        ..color = Color(r.color).withAlpha((230 * (1 - f)).round())
        ..strokeWidth = r.width * (1 - f) + 1;
      canvas.drawCircle(r.at, r.from + (r.to - r.from) * e, _stroke);
    }
    for (final s in _slashes) {
      _renderSlash(canvas, s);
    }
    for (final p in _live) {
      final f = 1 - p.life / p.max, s = p.size * (0.4 + 0.6 * f);
      _paint.color = Color(p.color)
          .withAlpha((255 * math.min(1, f * 1.8)).round());
      canvas.drawRect(Rect.fromLTWH(p.x - s / 2, p.y - s / 2, s, s), _paint);
    }
    for (final t in _texts) {
      t.painter.paint(canvas, Offset(t.x, t.y));
    }
  }

  /// A crescent that sweeps across the swing and thins out.
  void _renderSlash(Canvas canvas, _Slash s) {
    final f = s.t / _Slash.life;
    final dir = s.flip ? -1.0 : 1.0;
    final head = s.angle + dir * s.halfArc * (-1 + 2 * math.min(1, f * 1.5));
    final tail =
        s.angle + dir * s.halfArc * (-1 + 2 * math.max(0, f * 1.6 - .6));
    final path = Path();
    const n = 10;
    for (var i = 0; i <= n; i++) {
      final a = tail + (head - tail) * i / n;
      final o = s.at + Offset(math.cos(a), math.sin(a)) * s.reach;
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    for (var i = n; i >= 0; i--) {
      final a = tail + (head - tail) * i / n;
      final thick = 0.36 * math.sin(math.pi * math.pow(i / n, 1.7));
      final o = s.at + Offset(math.cos(a), math.sin(a)) * s.reach * (1 - thick);
      path.lineTo(o.dx, o.dy);
    }
    path.close();
    _paint.color = Color(s.color).withAlpha((220 * (1 - f * f)).round());
    canvas.drawPath(path, _paint);
  }
}

/// A marked circle on the ground that goes off after [delay]. Every area
/// attack uses it, so danger always looks the same: red and filling up.
class Hazard extends PositionComponent with HasGameReference<ApeironGame> {
  Hazard({
    required Vector2 at,
    required this.radius,
    required this.delay,
    required this.damage,
    this.effect = HitEffect.none,
    this.hurtsEnemies = false,
    this.hot = 0xFFFF9A40,
    this.cool = 0xFFB03018,
    this.mirror = false,
  }) : super(position: at, priority: -400);

  final double radius;
  final double delay;
  final int damage;
  final HitEffect effect;

  /// Barrel-style blasts also hit monsters.
  final bool hurtsEnemies;
  final int hot;
  final int cool;

  /// Guest-side copy: visuals only, damage arrives from the host.
  final bool mirror;
  double _t = 0;
  static final _fill = Paint();
  static final _edge = Paint()..style = PaintingStyle.stroke;

  @override
  void update(double dt) {
    _t += dt;
    if (_t < delay) return;
    removeFromParent();
    game.fx.explosion(position, radius, hot, cool);
    game.shake(radius > 50 ? 5 : 2.5);
    Sfx.play('boom', volume: radius > 50 ? 0.7 : 0.4);
    if (mirror) return;
    for (final h in game.heroes) {
      if (!h.isDead && h.position.distanceTo(position) <= radius + 6) {
        h.takeDamage(damage, effect: effect);
      }
    }
    if (hurtsEnemies) {
      for (final e in game.enemies.toList()) {
        if (e.position.distanceTo(position) <= radius + e.type.radius) {
          game.strike(e, (damage * 1.5).round(), from: position, knock: 240);
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final f = (_t / delay).clamp(0.0, 1.0);
    _fill.color = const Color(0x38E03020);
    canvas.drawCircle(Offset.zero, radius, _fill);
    _fill.color = const Color(0x60F04028);
    canvas.drawCircle(Offset.zero, radius * f, _fill);
    _edge
      ..color = Color.fromARGB(150 + (100 * f).round(), 255, 90, 60)
      ..strokeWidth = 2;
    canvas.drawCircle(Offset.zero, radius, _edge);
    // A pale outer line keeps it readable on every floor colour.
    _edge
      ..color = const Color(0x70FFE8D0)
      ..strokeWidth = 1;
    canvas.drawCircle(Offset.zero, radius + 1.5, _edge);
  }
}
