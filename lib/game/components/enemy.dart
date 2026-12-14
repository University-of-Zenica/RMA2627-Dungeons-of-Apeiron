import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../combat/enemy_types.dart';
import '../combat/progression.dart';
import 'player.dart';
import 'projectile.dart';

enum _DashState { approach, windup, dash, recover }

/// One enemy, driven by its [EnemyType.behavior]. Stats are scaled by the
/// room difficulty.
class Enemy extends PositionComponent with HasGameReference<ApeironGame> {
  Enemy({
    required this.type,
    required Vector2 start,
    double difficulty = 1,
    this.mirror = false,
    int? netId,
  }) : netId = netId ?? _nextId++,
       maxHp = CombatMath.scale(type.hp, difficulty),
       damage = CombatMath.scale(type.damage, difficulty),
       super(
         position: start,
         size: Vector2.all(type.radius * 2),
         anchor: Anchor.center,
       ) {
    hp = maxHp;
  }

  static int _nextId = 1;

  final EnemyType type;

  /// Co-op id shared by host and guest.
  final int netId;

  /// Guest-side copy: moved by host snapshots, runs no AI.
  final bool mirror;
  final Vector2 netPosition = Vector2.zero();
  final int maxHp;
  final int damage;
  late int hp;

  double _contactCooldown = 0;
  double _shootCooldown = 1.2;
  double _hitFlash = 0;
  double _burstTimer = 3;
  bool get isBoss => kBossTypes.contains(type);

  // dash
  _DashState _dash = _DashState.approach;
  double _dashTimer = 1.0;
  Vector2 _dashDir = Vector2.zero();

  // explode
  double _fuse = -1;

  bool get isDead => hp <= 0;

  double get _radius => type.radius;

  void hurt(int amount) {
    if (isDead) return;
    hp -= amount;
    _hitFlash = 0.12;
    if (hp <= 0) removeFromParent();
  }

  Damageable? _target;

  Vector2 get _toPlayer =>
      (_target?.position ?? game.player.position) - position;

  void _step(Vector2 dir, double speed, double dt) {
    if (dir.length2 == 0) return;
    final d = dir.normalized() * speed * dt;
    final p = game.room.move(
      Offset(position.x, position.y),
      Offset(d.x, d.y),
      _radius,
    );
    position.setValues(p.dx, p.dy);
  }

  void _contactDamage() {
    final t = _target;
    if (_contactCooldown > 0 || t == null || t.isDead) return;
    if (_toPlayer.length <= _radius + 11 + 2) {
      if (t.takeDamage(damage, effect: type.effect)) {
        _contactCooldown = 0.8;
      }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_contactCooldown > 0) _contactCooldown -= dt;
    if (_hitFlash > 0) _hitFlash -= dt;
    if (mirror) {
      position.lerp(netPosition, math.min(1, dt * 14));
      return;
    }
    _target = game.nearestHero(position);
    if (_target == null || !game.roomActive) return;

    if (isBoss) _updateBurst(dt);
    switch (type.behavior) {
      case EnemyBehavior.chase:
        _step(_toPlayer, type.speed, dt);
        _contactDamage();
      case EnemyBehavior.kite:
        final dist = _toPlayer.length;
        if (dist < 110) {
          _step(-_toPlayer, type.speed, dt);
        } else if (dist > 170) {
          _step(_toPlayer, type.speed, dt);
        }
        _shootCooldown -= dt;
        if (_shootCooldown <= 0 && dist < 260) {
          _shootCooldown = 1.8;
          game.world.add(
            Projectile(
              start: position.clone(),
              velocity: _toPlayer.normalized() * 150,
              damage: damage,
              effect: type.effect,
              room: game.room,
            ),
          );
        }
      case EnemyBehavior.dash:
        _updateDash(dt);
      case EnemyBehavior.explode:
        _updateExplode(dt);
    }
  }

  /// Boss pattern 2: a ring of projectiles every few seconds, with a
  /// telegraph (the ring on the ground) during the last 0.7 s.
  void _updateBurst(double dt) {
    _burstTimer -= dt;
    if (_burstTimer > 0) return;
    _burstTimer = 3.5;
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi * 2 / 10;
      game.world.add(
        Projectile(
          start: position.clone(),
          velocity: Vector2(math.cos(a), math.sin(a)) * 120,
          damage: (damage * 0.6).round(),
          effect: type.effect,
          room: game.room,
        ),
      );
    }
  }

  void _updateDash(double dt) {
    _dashTimer -= dt;
    switch (_dash) {
      case _DashState.approach:
        _step(_toPlayer, type.speed, dt);
        _contactDamage();
        if (_dashTimer <= 0 && _toPlayer.length < 170) {
          _dash = _DashState.windup;
          _dashTimer = 0.5;
        }
      case _DashState.windup:
        _dashDir = _toPlayer.normalized();
        if (_dashTimer <= 0) {
          _dash = _DashState.dash;
          _dashTimer = 0.35;
        }
      case _DashState.dash:
        _step(_dashDir, type.speed * 4.5, dt);
        _contactDamage();
        if (_dashTimer <= 0) {
          _dash = _DashState.recover;
          _dashTimer = 0.8;
        }
      case _DashState.recover:
        if (_dashTimer <= 0) {
          _dash = _DashState.approach;
          _dashTimer = 1.6;
        }
    }
  }

  void _updateExplode(double dt) {
    if (_fuse < 0) {
      _step(_toPlayer, type.speed, dt);
      if (_toPlayer.length < 30) _fuse = 0.6;
    } else {
      _fuse -= dt;
      if (_fuse <= 0) {
        for (final h in game.heroes) {
          if (!h.isDead && h.position.distanceTo(position) <= 52) {
            h.takeDamage(damage, effect: type.effect);
          }
        }
        hp = 0;
        removeFromParent();
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    var color = Color(type.color);
    final telegraph =
        (type.behavior == EnemyBehavior.dash && _dash == _DashState.windup) ||
        (type.behavior == EnemyBehavior.explode && _fuse >= 0);
    if (isBoss && _burstTimer < 0.7) {
      canvas.drawCircle(
        c,
        _radius + 14,
        Paint()
          ..color = const Color(0x88C03030)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    if (telegraph) {
      // Red ground circle warns about the incoming dash / blast.
      canvas.drawCircle(
        c,
        type.behavior == EnemyBehavior.explode ? 52 : _radius + 8,
        Paint()..color = const Color(0x44C03030),
      );
    }
    if (_hitFlash > 0) color = const Color(0xFFFFFFFF);
    canvas.drawCircle(c, _radius, Paint()..color = color);
    canvas.drawCircle(
      c,
      _radius,
      Paint()
        ..color = const Color(0xAA000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    // HP bar
    final w = _radius * 2;
    final frac = math.max(0, hp) / maxHp;
    canvas.drawRect(
      Rect.fromLTWH(0, -6, w, 3),
      Paint()..color = const Color(0xAA000000),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, -6, w * frac, 3),
      Paint()..color = const Color(0xFFB03030),
    );
  }
}
