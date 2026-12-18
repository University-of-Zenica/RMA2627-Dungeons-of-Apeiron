import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../ui/gen_art.dart';
import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../generation/seeded_random.dart';
import '../combat/enemy_types.dart';
import 'enemy.dart';
import 'player.dart';
import 'projectile.dart';

/// How a skill's ground effect looks. A sprite at
/// `assets/images/gen/effects/<name>.png` replaces the drawn look.
enum ZoneLook {
  fire,
  frost,
  thorns,
  light,
  incense,
  crack,
  rain,
  mark,
  anvil,
  trap,

  /// Draws nothing (timers for skills that act on their own).
  none,
}

/// A patch of ground (circle, or a band from [from] to [to]) that does
/// something every [tick] seconds to the enemies on it. With a [delay] it
/// first shows where it will land, then calls [onLand] once.
class SkillZone extends PositionComponent with HasGameReference<ApeironGame> {
  SkillZone({
    required Vector2 at,
    required this.radius,
    required this.life,
    required this.look,
    this.tick = .5,
    this.delay = 0,
    this.onTick,
    this.onLand,
    this.onUpdate,
    Vector2? to,
    this.followed,
  }) : to = to?.clone(),
       super(position: at.clone(), priority: look == ZoneLook.anvil ? 0 : 2);

  final double radius;
  double life;
  final ZoneLook look;
  final double tick;
  double delay;
  final void Function(List<Enemy> inside)? onTick;
  final void Function(Vector2 at)? onLand;
  final void Function(SkillZone zone, double dt)? onUpdate;

  /// Other end of a band (Wall of Flame, Fault Line), in world space.
  final Vector2? to;

  /// Moves with this component (Incense around the healer).
  final PositionComponent? followed;

  double _t = 0, _tick = 0;
  bool _landed = false;

  bool get landed => _landed;

  bool covers(Vector2 p, [double extra = 0]) {
    final b = to;
    if (b == null) return p.distanceTo(position) <= radius + extra;
    final ab = b - position, ap = p - position;
    final f = (ap.dot(ab) / ab.length2).clamp(0.0, 1.0);
    return p.distanceTo(position + ab * f) <= radius + extra;
  }

  List<Enemy> get inside => [
    for (final e in game.enemies)
      if (!e.isDead && covers(e.position, e.type.radius)) e,
  ];

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    final f = followed;
    if (f != null) position.setFrom(f.position);
    if (delay > 0) {
      delay -= dt;
      if (delay > 0) return;
    }
    if (!_landed) {
      _landed = true;
      onLand?.call(position);
      _tick = tick;
    }
    onUpdate?.call(this, dt);
    life -= dt;
    _tick += dt;
    if (_tick >= tick && onTick != null) {
      _tick = 0;
      onTick!(inside);
    }
    if (life <= 0) removeFromParent();
  }

  static final _pen = Paint()..isAntiAlias = false;
  static final _blit = Paint()..filterQuality = FilterQuality.none;

  @override
  void render(Canvas canvas) {
    if (look == ZoneLook.none) return;
    final fade = math.min(1.0, life * 2).clamp(0.0, 1.0);
    if (delay > 0 && look != ZoneLook.anvil) {
      // Where it will land: a pulsing ring of pixels.
      final n = 20;
      final pulse = .6 + .4 * math.sin(_t * 14);
      _pen.color = Color.fromRGBO(255, 90, 50, pulse);
      for (var i = 0; i < n; i++) {
        final a = i * math.pi * 2 / n + _t;
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(math.cos(a) * radius, math.sin(a) * radius * .7),
            width: 4,
            height: 4,
          ),
          _pen,
        );
      }
      return;
    }
    final gen = GenArt.image('effects/${look.name}');
    if (gen != null && to == null) {
      _blit.color = Color.fromRGBO(255, 255, 255, fade);
      canvas.drawImageRect(
        gen,
        Rect.fromLTWH(0, 0, gen.width.toDouble(), gen.height.toDouble()),
        Rect.fromCenter(
          center: Offset.zero,
          width: radius * 2,
          height: radius * 2 * gen.height / gen.width,
        ),
        _blit,
      );
      return;
    }
    switch (look) {
      case ZoneLook.anvil:
        _anvil(canvas);
      case ZoneLook.trap:
        _trap(canvas);
      default:
        _speckle(canvas, fade);
    }
  }

  (List<int>, double) get _palette => switch (look) {
    ZoneLook.fire => ([0xFFFF6A20, 0xFFFFB040, 0xFFFFF0A0], 1),
    ZoneLook.frost => ([0xFF70B8F0, 0xFFB8E0FF, 0xFFFFFFFF], .7),
    ZoneLook.thorns => ([0xFF2E4A1C, 0xFF5E8A3A, 0xFF9AC060], .9),
    ZoneLook.light => ([0xFFE0B840, 0xFFFFE890, 0xFFFFFFF0], .6),
    ZoneLook.incense => ([0xFF6A5A7A, 0xFF9A8AA8, 0xFFD0C8D8], .5),
    ZoneLook.crack => ([0xFF1A1010, 0xFF70B8F0, 0xFFE8F8FF], 1),
    ZoneLook.rain => ([0xFFE8D8B0, 0xFFFFFFFF, 0xFF8A7A60], .8),
    _ => ([0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF], .5),
  };

  /// Flickering pixel squares filling the area, re-rolled a few times a
  /// second, like the dungeon's flames.
  void _speckle(Canvas canvas, double fade) {
    final (cols, density) = _palette;
    final frame = (_t * 8).floor();
    final r = SeededRandom(frame * 31 + hashCode);
    final b = to;
    final count =
        (b == null
            ? radius * radius / 22
            : (b - position).length * radius / 11) *
        density;
    for (var i = 0; i < count; i++) {
      Offset p;
      if (b == null) {
        final a = r.nextDouble() * math.pi * 2;
        final d = math.sqrt(r.nextDouble()) * radius;
        p = Offset(math.cos(a) * d, math.sin(a) * d * .75);
      } else {
        final along = (b - position) * r.nextDouble();
        final side = Vector2(-along.y, along.x);
        final off = side.length2 > 0
            ? side.normalized() * ((r.nextDouble() * 2 - 1) * radius * .6)
            : Vector2.zero();
        p = Offset(along.x + off.x, along.y + off.y);
      }
      final c = cols[r.nextInt(cols.length)];
      _pen.color = Color(c)
          .withValues(alpha: fade * (.55 + r.nextDouble() * .45));
      final s = look == ZoneLook.rain ? 2.0 : 3.0 + r.nextInt(3);
      canvas.drawRect(
        Rect.fromLTWH(p.dx, p.dy, s, look == ZoneLook.rain ? 8 : s),
        _pen,
      );
    }
    if (look == ZoneLook.thorns || look == ZoneLook.light) {
      // A solid rim so the edge is readable.
      final n = (radius / 4).round();
      for (var i = 0; i < n; i++) {
        final a = i * math.pi * 2 / n;
        _pen.color = Color(cols[1]).withValues(alpha: fade);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(math.cos(a) * radius, math.sin(a) * radius * .75),
            width: 4,
            height: look == ZoneLook.thorns ? 7 : 4,
          ),
          _pen,
        );
      }
    }
  }

  void _anvil(Canvas canvas) {
    final drop = delay > 0 ? -60 * delay : 0.0;
    canvas.save();
    canvas.translate(0, drop);
    _pen.color = const Color(0xFF151214);
    canvas.drawRect(const Rect.fromLTWH(-17, -15, 34, 9), _pen);
    canvas.drawRect(const Rect.fromLTWH(-9, -7, 18, 14), _pen);
    canvas.drawRect(const Rect.fromLTWH(-14, 5, 28, 8), _pen);
    _pen.color = const Color(0xFF5A5C66);
    canvas.drawRect(const Rect.fromLTWH(-15, -13, 30, 5), _pen);
    canvas.drawRect(const Rect.fromLTWH(-7, -7, 14, 12), _pen);
    canvas.drawRect(const Rect.fromLTWH(-12, 6, 24, 5), _pen);
    _pen.color = const Color(0xFF9A9CA8);
    canvas.drawRect(const Rect.fromLTWH(-15, -13, 30, 2), _pen);
    canvas.restore();
  }

  void _trap(Canvas canvas) {
    final armed = _t > .3;
    _pen.color = Color(armed ? 0xCCB8E0FF : 0x6670B8F0);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + .3;
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(math.cos(a) * 9, math.sin(a) * 7),
          width: 3,
          height: 6,
        ),
        _pen,
      );
    }
    _pen.color = const Color(0xFFE8F8FF);
    canvas.drawRect(const Rect.fromLTWH(-2, -2, 4, 4), _pen);
  }
}

/// Thunderhead: a storm cloud over the hero that strikes enemies below.
class StormCloud extends PositionComponent with HasGameReference<ApeironGame> {
  StormCloud({
    required this.anchor0,
    required this.life,
    required this.onStrike,
  }) : super(priority: 60002);

  final PositionComponent anchor0;
  double life;
  final void Function(Vector2 from) onStrike;
  double _t = 0, _next = .3;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    life -= dt;
    position.setFrom(anchor0.position + Vector2(0, -46));
    _next -= dt;
    if (_next <= 0) {
      _next = .5;
      onStrike(position.clone());
    }
    if (life <= 0) removeFromParent();
  }

  static final _pen = Paint()..isAntiAlias = false;

  @override
  void render(Canvas canvas) {
    final gen = GenArt.image('skills/thunderhead');
    if (gen != null) {
      canvas.drawImageRect(
        gen,
        Rect.fromLTWH(0, 0, gen.width.toDouble(), gen.height.toDouble()),
        const Rect.fromLTWH(-28, -16, 56, 32),
        GameArt.pixelPaint,
      );
      return;
    }
    final bob = (math.sin(_t * 3) * 2).roundToDouble();
    for (final (x, y, w, h, c) in const [
      (-26.0, -6.0, 52.0, 14.0, 0xFF2A2E40),
      (-18.0, -14.0, 22.0, 10.0, 0xFF3A3F56),
      (0.0, -16.0, 18.0, 12.0, 0xFF3A3F56),
      (-22.0, -8.0, 44.0, 6.0, 0xFF4E546E),
      (-24.0, 6.0, 48.0, 3.0, 0xFF1A1C28),
    ]) {
      _pen.color = Color(c);
      canvas.drawRect(Rect.fromLTWH(x, y + bob, w, h), _pen);
    }
    if ((_t * 6).floor().isEven) {
      _pen.color = const Color(0xFFFFF4A0);
      canvas.drawRect(Rect.fromLTWH(-4, 9 + bob, 3, 6), _pen);
    }
  }
}

/// Choir: three saint-lights circling a hero.
class SaintLights extends PositionComponent with HasGameReference<ApeironGame> {
  SaintLights({
    required this.anchor0,
    required this.life,
    required this.onShoot,
    required this.onPulse,
    this.count = 3,
  }) : super(priority: 60002);

  final PositionComponent anchor0;
  double life;

  /// How many lights circle the hero.
  final int count;

  /// Called with each light's position when it fires.
  final void Function(Vector2 from) onShoot;

  /// Once a second, with the centre (heals heroes near it).
  final void Function(Vector2 at) onPulse;
  double _t = 0, _shot = .4, _pulse = 0;

  Vector2 _light(int i) {
    final a = _t * 2.4 + i * math.pi * 2 / count;
    return anchor0.position + Vector2(math.cos(a) * 34, math.sin(a) * 26 - 8);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    life -= dt;
    _shot -= dt;
    _pulse += dt;
    if (_shot <= 0) {
      _shot = .9 / count;
      onShoot(_light((_t * 10).floor() % count));
    }
    if (_pulse >= 1) {
      _pulse = 0;
      onPulse(anchor0.position.clone());
    }
    if (life <= 0) removeFromParent();
  }

  static final _pen = Paint()..isAntiAlias = false;

  @override
  void render(Canvas canvas) {
    final gen = GenArt.image('skills/saint_light');
    for (var i = 0; i < count; i++) {
      final p = _light(i);
      final at = Offset(p.x, p.y);
      if (gen != null) {
        canvas.drawImageRect(
          gen,
          Rect.fromLTWH(0, 0, gen.width.toDouble(), gen.height.toDouble()),
          Rect.fromCenter(center: at, width: 16, height: 16),
          GameArt.pixelPaint,
        );
        continue;
      }
      _pen.color = const Color(0x55FFE890);
      canvas.drawRect(Rect.fromCenter(center: at, width: 14, height: 14), _pen);
      _pen.color = const Color(0xFFFFE070);
      canvas.drawRect(Rect.fromCenter(center: at, width: 8, height: 8), _pen);
      _pen.color = const Color(0xFFFFFFF0);
      canvas.drawRect(Rect.fromCenter(center: at, width: 4, height: 4), _pen);
    }
  }
}

/// Mirror Self: an illusion of the mage that enemies go after, casting
/// bolts of its own.
class MirrorDecoy extends PositionComponent
    with HasGameReference<ApeironGame>
    implements Damageable {
  MirrorDecoy({
    required Vector2 at,
    required this.hp,
    required this.life,
    required this.sprite,
    required this.onCast,
  }) : super(
         position: at.clone(),
         size: Vector2.all(Player.radius * 2),
         anchor: Anchor.center,
       );

  int hp;
  double life;
  final String? sprite;
  final void Function(Vector2 from) onCast;
  double _t = 0, _cast = .3;

  @override
  bool get isDead => hp <= 0 || life <= 0;

  @override
  bool takeDamage(int raw, {HitEffect effect = HitEffect.none}) {
    if (isDead) return false;
    hp -= raw;
    game.fx.burst(position, 0xFF9AB8F0, count: 6);
    if (isDead) _vanish();
    return true;
  }

  void _vanish() {
    game.fx.burst(position, 0xFFB8D0FF, count: 18, speed: 120);
    removeFromParent();
  }

  @override
  void onRemove() {
    game.decoys.remove(this);
    super.onRemove();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    life -= dt;
    priority = position.y.round();
    _cast -= dt;
    if (_cast <= 0) {
      _cast = .45;
      onCast(position.clone());
    }
    if (life <= 0) _vanish();
  }

  @override
  void render(Canvas canvas) {
    final frames = sprite == null || !GameArt.ready
        ? null
        : GameArt.character(sprite!, moving: false);
    const feet = Offset(Player.radius, Player.radius * 2 + 2);
    if (frames == null) {
      canvas.drawCircle(
        const Offset(Player.radius, Player.radius),
        Player.radius,
        Paint()..color = const Color(0x889AB8F0),
      );
      return;
    }
    GameArt.drawAnim(
      canvas,
      frames,
      _t,
      feet,
      GameArt.heroScale,
      tint: const Color(0xFF8AB0F0),
      alpha: 150 + (40 * math.sin(_t * 8)).round(),
    );
  }
}

/// Removes enemy shots that hit [zone] (the anvil stops arrows).
void blockShots(ApeironGame game, SkillZone zone, double radius) {
  for (final p in game.world.children.whereType<Projectile>().toList()) {
    if (p.position.distanceTo(zone.position) <= radius) {
      game.fx.burst(p.position, 0xFFB0A080, count: 4, speed: 60, size: 2);
      p.removeFromParent();
    }
  }
}
