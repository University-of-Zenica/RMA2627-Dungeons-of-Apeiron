import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../art/sfx.dart';
import '../combat/attack_style.dart';
import '../combat/enemy_types.dart';
import '../world/test_room.dart';
import 'enemy.dart';
import 'player.dart';

final _paint = Paint();

/// Draws an enemy shot of [kind] flying towards [angle], centred on the
/// origin. Shared by [Projectile] and the co-op ghosts.
void drawShot(Canvas canvas, ShotKind kind, double angle, double t) {
  if (kind == ShotKind.arrow) {
    final arrow = GameArt.still('weapon_arrow');
    if (arrow != null) {
      GameArt.drawWeapon(
        canvas,
        arrow,
        Offset.zero,
        angle + math.pi / 2,
        centred: true,
        scale: 1.2,
      );
      return;
    }
  }
  final (outer, inner) = switch (kind) {
    ShotKind.arrow => (0xFFB09060, 0xFFE8D8B0),
    ShotKind.orb => (0xFF7A3AB8, 0xFFE0B0FF),
    ShotKind.venom => (0xFF4A8A2A, 0xFFC8F070),
    ShotKind.fire => (0xFFD04818, 0xFFFFD870),
  };
  final r = 5 + math.sin(t * 18) * 0.8;
  _paint.color = Color(outer).withAlpha(70);
  canvas.drawCircle(Offset.zero, r + 4, _paint);
  _paint.color = Color(outer);
  canvas.drawCircle(Offset.zero, r, _paint);
  _paint.color = Color(inner);
  canvas.drawCircle(
    Offset(math.cos(angle), math.sin(angle)) * 1.2,
    r * .5,
    _paint,
  );
}

/// Enemy projectile: flies straight, vanishes on walls, hurts heroes. A
/// shielded hero throws it back at the monsters.
class Projectile extends PositionComponent with HasGameReference<ApeironGame> {
  Projectile({
    required Vector2 start,
    required this.velocity,
    required this.damage,
    required this.effect,
    required this.room,
    this.kind = ShotKind.orb,
  }) : super(position: start, priority: 60000);

  static const radius = 5.0;

  final Vector2 velocity;
  final int damage;
  final HitEffect effect;
  final TestRoom room;
  final ShotKind kind;
  bool reflected = false;
  double _life = 4;
  double _t = 0;

  double get heading => math.atan2(velocity.y, velocity.x);

  @override
  void update(double dt) {
    super.update(dt);
    _life -= dt;
    _t += dt;
    position.addScaled(velocity, dt);
    if (_life <= 0 || room.stopsShot(Offset(position.x, position.y), 3)) {
      game.fx.burst(position, 0xFFB0A080, count: 4, speed: 60, size: 2);
      removeFromParent();
      return;
    }
    if (reflected) {
      for (final e in game.enemies.toList()) {
        if (e.position.distanceTo(position) <= radius + e.type.radius + 3) {
          game.strike(e, damage * 2, from: position - velocity, knock: 120);
          removeFromParent();
          return;
        }
      }
      return;
    }
    for (final hero in game.heroes) {
      if (hero.isDead ||
          position.distanceTo(hero.position) > radius + Player.radius) {
        continue;
      }
      if (hero is Player && hero.shielded) {
        reflected = true;
        velocity.scale(-1.6);
        _life = 2;
        game.fx.burst(position, 0xFFB8DCFF, count: 8);
        return;
      }
      if (hero.takeDamage(damage, effect: effect)) {
        removeFromParent();
        return;
      }
    }
  }

  @override
  void render(Canvas canvas) => drawShot(canvas, kind, heading, _t);
}

/// A shot fired by the local hero.
class HeroShot extends PositionComponent with HasGameReference<ApeironGame> {
  HeroShot({
    required Vector2 start,
    required this.velocity,
    required this.damage,
    required this.kind,
    this.knock = 80,
    this.heavy = false,
    this.blast = 0,
    this.pierce = 0,
    this.heal = 0,
    this.trait = WeaponTrait.none,
    this.life = 1.1,
  }) : super(position: start, priority: 60001);

  final Vector2 velocity;
  final int damage;
  final HeroShotKind kind;
  final double knock;
  final bool heavy;
  final double blast;
  int pierce;
  final int heal;
  final WeaponTrait trait;

  /// Seconds of flight left.
  double life;
  double _t = 0;
  double _puff = 0;
  final _struck = <Enemy>{};

  double get _size => kind == HeroShotKind.fireball ? 10 : (heavy ? 7 : 5);

  (int, int) get _colors => switch ((trait, kind)) {
    (_, HeroShotKind.fireball) => (0xFFF06020, 0xFFFFE080),
    (WeaponTrait.burn, _) => (0xFFE87830, 0xFFFFE0A0),
    (WeaponTrait.chill, _) => (0xFF70B8F0, 0xFFE8F8FF),
    (WeaponTrait.chain, _) => (0xFFD8D070, 0xFFFFFFE0),
    (WeaponTrait.leech, _) => (0xFFD05060, 0xFFFFD0C8),
    (_, HeroShotKind.arrow) => (0xFFE8D8B0, 0xFFFFFFFF),
    (_, HeroShotKind.arcane) => (0xFF5A7AF0, 0xFFD8E4FF),
    (_, HeroShotKind.holy) => (0xFFE0B840, 0xFFFFF8D0),
  };

  @override
  void update(double dt) {
    super.update(dt);
    life -= dt;
    _t += dt;
    _puff += dt;
    position.addScaled(velocity, dt);
    if (_puff > 0.025 &&
        (kind != HeroShotKind.arrow || heavy || trait != WeaponTrait.none)) {
      _puff = 0;
      final fire = kind == HeroShotKind.fireball;
      game.fx.burst(
        position,
        _colors.$1,
        count: fire ? 3 : 1,
        speed: fire ? 45 : 20,
        size: fire ? 7 : 4,
        life: fire ? 0.45 : 0.3,
        gravity: fire ? -50 : 0,
      );
    }
    for (final e in game.enemies.toList()) {
      if (_struck.contains(e) ||
          e.position.distanceTo(position) > _size + e.type.radius + 3) {
        continue;
      }
      _struck.add(e);
      if (blast > 0) return _explode();
      _hit(e);
      if (pierce-- <= 0) {
        removeFromParent();
        return;
      }
    }
    if (life <= 0 || game.room.stopsShot(Offset(position.x, position.y), 3)) {
      if (blast > 0) return _explode();
      game.fx.burst(position, _colors.$1, count: 5, speed: 70);
      removeFromParent();
    }
  }

  void _hit(Enemy e, {Vector2? from}) {
    game.strike(
      e,
      damage,
      from: from ?? position - velocity,
      knock: knock,
      heavy: heavy,
      trait: trait,
    );
    if (heal > 0) game.player.heal(heal);
  }

  void _explode() {
    removeFromParent();
    final (hot, cool) = switch (kind) {
      HeroShotKind.fireball => (0xFFFFB040, 0xFFE04818),
      HeroShotKind.holy => (0xFFFFF0B0, 0xFFE0B840),
      _ => (0xFFC0D0FF, 0xFF5A7AF0),
    };
    game.fx.explosion(position, blast, hot, cool);
    if (kind == HeroShotKind.fireball) {
      Sfx.play('boom');
      game.shake(6);
    }
    for (final e in game.enemies.toList()) {
      if (e.position.distanceTo(position) <= blast + e.type.radius) {
        _hit(e, from: position);
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final angle = math.atan2(velocity.y, velocity.x);
    final arrow = kind == HeroShotKind.arrow
        ? GameArt.still('weapon_arrow')
        : null;
    if (arrow != null) {
      GameArt.drawWeapon(
        canvas,
        arrow,
        Offset.zero,
        angle + math.pi / 2,
        centred: true,
        scale: heavy ? 1.8 : 1.3,
      );
      return;
    }
    final (outer, inner) = _colors;
    final r = _size * (1 + 0.12 * math.sin(_t * 30));
    _paint.color = Color(outer).withAlpha(80);
    canvas.drawCircle(Offset.zero, r * 1.7, _paint);
    _paint.color = Color(outer);
    canvas.drawCircle(Offset.zero, r, _paint);
    _paint.color = Color(inner);
    canvas.drawCircle(Offset.zero, r * 0.55, _paint);
  }
}
