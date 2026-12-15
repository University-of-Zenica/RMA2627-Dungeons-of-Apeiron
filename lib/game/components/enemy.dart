import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show protected;

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../combat/enemy_types.dart';
import '../combat/progression.dart';
import 'player.dart';
import 'projectile.dart';

/// Every enemy runs the same loop. The wind-up is always visible, so each
/// attack can be read and dodged; recovery and stun are the openings.
enum EnemyState { spawn, approach, windup, act, recover, stun }

/// One enemy, driven by its [EnemyType.behavior]. Stats are scaled by the
/// room difficulty. Bosses extend this with their own move sets.
class Enemy extends PositionComponent with HasGameReference<ApeironGame> {
  Enemy({
    required this.type,
    required Vector2 start,
    double difficulty = 1,
    this.mirror = false,
    this.elite = EliteKind.none,
    int? netId,
  }) : netId = netId ?? _nextId++,
       maxHp = CombatMath.scale(
         type.hp,
         difficulty * (elite == EliteKind.none ? 1 : 2.2),
       ),
       damage = CombatMath.scale(
         type.damage,
         CombatMath.damageDifficulty(difficulty) *
             (elite == EliteKind.none ? 1 : 1.2),
       ),
       super(
         position: start,
         size: Vector2.all(type.radius * 2),
         anchor: Anchor.center,
       ) {
    hp = maxHp;
    _wobble = (this.netId * 0.37) % 1;
    netPosition.setFrom(start);
  }

  static int _nextId = 1;

  final EnemyType type;
  final EliteKind elite;

  /// Co-op id shared by host and guest.
  final int netId;

  /// Guest-side copy: moved by host snapshots, runs no AI.
  final bool mirror;
  final Vector2 netPosition = Vector2.zero();
  final int maxHp;
  final int damage;
  late int hp;

  EnemyState state = EnemyState.spawn;

  /// Time spent in [state].
  double stateTime = 0;

  /// Locked attack direction (unit vector).
  final Vector2 aim = Vector2(1, 0);

  @protected
  double cooldown = 0.4;
  @protected
  Damageable? target;
  late double _wobble;
  double _t = 0;
  double _hitFlash = 0;
  bool _flip = false;
  bool _moving = false;
  bool _struck = false;
  double _thinkIn = 0;
  Offset _steer = Offset.zero;
  final Vector2 _knock = Vector2.zero();
  final Vector2 _lastPos = Vector2.zero();
  final Vector2 _leapFrom = Vector2.zero();
  final Vector2 _leapTo = Vector2.zero();

  bool get isBoss => kBossTypes.contains(type);
  bool get isDead => hp <= 0;
  double get radius => type.radius;

  /// Multiplier for movement (raised by enraged bosses).
  @protected
  double get haste => 1;
  double get pace =>
      type.speed * (elite == EliteKind.frenzied ? 1.35 : 1) * haste;
  double get _tempo => elite == EliteKind.frenzied ? 0.7 : 1;

  /// Is this enemy currently committing to an attack?
  bool get isAttacking => state == EnemyState.windup || state == EnemyState.act;

  Offset get _pos => Offset(position.x, position.y);

  @protected
  Vector2 get toTarget => (target?.position ?? game.player.position) - position;

  /// White blink when struck.
  void flash() => _hitFlash = 0.12;

  /// Damage dealt to it; [knock] pushes it away from [from], [heavy] hits
  /// interrupt ordinary enemies mid-attack. Returns the HP lost.
  int hurt(int amount, {Vector2? from, double knock = 0, bool heavy = false}) {
    if (isDead) return 0;
    final steady = isBoss || elite == EliteKind.stalwart;
    final dealt = elite == EliteKind.stalwart
        ? math.max(1, (amount * 0.7).round())
        : amount;
    hp -= dealt;
    flash();
    if (isDead || steady) return dealt;
    if (from != null && knock > 0) {
      final away = position - from;
      if (away.length2 < 1) away.setValues(1, 0);
      _knock.setFrom(away.normalized() * (knock * 10 / radius));
    }
    if (heavy && state != EnemyState.spawn) {
      enter(EnemyState.stun);
      cooldown = 0.45;
    }
    return dealt;
  }

  /// Switches state (also used by co-op snapshots on the guest).
  void enter(EnemyState next) {
    state = next;
    stateTime = 0;
    _struck = false;
  }

  /// Moves along [dir]; returns false when something blocked the way.
  @protected
  bool step(Vector2 dir, double speed, double dt) {
    if (dir.length2 == 0 || dt == 0) return true;
    final d = dir.normalized() * (speed * dt);
    final p = game.room.move(_pos, Offset(d.x, d.y), radius);
    final moved = (p - _pos).distance;
    position.setValues(p.dx, p.dy);
    return moved > d.length * 0.5;
  }

  /// Walks towards [to] around walls and pits.
  @protected
  void walkTo(Vector2 to, double speed, double dt) {
    _thinkIn -= dt;
    if (_thinkIn <= 0) {
      _thinkIn = 0.1;
      _steer = game.room.steer(_pos, Offset(to.x, to.y), radius);
    }
    step(Vector2(_steer.dx, _steer.dy), speed, dt);
  }

  @protected
  bool get canSeeTarget {
    final t = target!.position;
    return game.room.clearPath(_pos, Offset(t.x, t.y), 4, shot: true);
  }

  @protected
  void aimAtTarget() {
    final d = toTarget;
    if (d.length2 > 0) aim.setFrom(d.normalized());
  }

  @protected
  void shoot(double angle, double speed, ShotKind kind, {double power = 1}) {
    final dir = Vector2(math.cos(angle), math.sin(angle));
    game.world.add(
      Projectile(
        start: position + dir * (radius * 0.6),
        velocity: dir * speed,
        damage: math.max(1, (damage * power).round()),
        effect: type.effect,
        room: game.room,
        kind: kind,
      ),
    );
  }

  /// Hits every hero within [reach] in front; true if one was in range.
  @protected
  bool hitAhead(double reach, double halfArc) {
    var any = false;
    for (final h in game.heroes) {
      if (h.isDead) continue;
      final d = h.position - position;
      if (d.length > reach + Player.radius) continue;
      if (d.length > radius && d.normalized().dot(aim) < math.cos(halfArc)) {
        continue;
      }
      h.takeDamage(damage, effect: type.effect);
      any = true;
    }
    return any;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    stateTime += dt;
    _hitFlash = math.max(0, _hitFlash - dt);
    final dx = position.x - _lastPos.x;
    _moving = (position - _lastPos).length2 > 0.01;
    if (dx.abs() > 0.1 && _knock.length2 < 100) _flip = dx < 0;
    if (isAttacking) _flip = aim.x < 0;
    _lastPos.setFrom(position);
    priority = position.y.round();
    if (mirror) {
      position.lerp(netPosition, math.min(1, dt * 14));
      return;
    }
    if (_knock.length2 > 1) {
      final free = step(_knock, _knock.length, dt);
      _knock.scale(free ? math.max(0, 1 - 9 * dt) : 0);
    }
    if (state == EnemyState.spawn) {
      if (stateTime >= 0.55) enter(EnemyState.approach);
      return;
    }
    target = game.nearestHero(position);
    if (target == null || !game.roomActive) return;
    cooldown = math.max(0, cooldown - dt);
    if (state == EnemyState.stun) {
      if (cooldown <= 0) {
        cooldown = 0.3;
        enter(EnemyState.approach);
      }
      return;
    }
    think(dt);
  }

  /// Chooses and runs the current move.
  @protected
  void think(double dt) {
    switch (type.behavior) {
      case EnemyBehavior.chase:
        _melee(dt);
      case EnemyBehavior.leap:
        _leap(dt);
      case EnemyBehavior.kite:
        _kite(dt);
      case EnemyBehavior.dash:
        _charge(dt);
      case EnemyBehavior.explode:
        _bomb(dt);
    }
  }

  void _recover(double seconds, double nextAttack) {
    if (stateTime < seconds * _tempo) return;
    cooldown = nextAttack * _tempo;
    enter(EnemyState.approach);
  }

  /// Rats and skeletons: close in, wind up, lunge with a swing.
  void _melee(double dt) {
    final quick = type.id == 'rat';
    final reach = quick ? 26.0 : 36.0;
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > reach + 4) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          aimAtTarget();
          enter(EnemyState.windup);
        } else {
          _circle(dt, reach + 8);
        }
      case EnemyState.windup:
        if (stateTime >= (quick ? 0.28 : 0.45) * _tempo) {
          enter(EnemyState.act);
          game.fx.slash(
            position,
            math.atan2(aim.y, aim.x),
            reach + 14,
            0.9,
            0xFFE8E0D0,
          );
        }
      case EnemyState.act:
        step(aim, 190, dt);
        if (!_struck) _struck = hitAhead(reach, 1.0);
        if (stateTime >= 0.14) enter(EnemyState.recover);
      case EnemyState.recover:
        _recover(quick ? 0.35 : 0.5, 0.5 + _wobble * 0.6);
      default:
    }
  }

  /// Strafes around the hero while waiting for its turn.
  void _circle(double dt, double keep) {
    final d = toTarget;
    if (d.length2 < 1) return;
    final side = netId.isEven ? 1.0 : -1.0;
    final tangent = Vector2(-d.y, d.x).normalized() * side;
    final pull = d.normalized() * (d.length < keep ? -0.7 : 0.4);
    step(tangent + pull, pace * 0.55, dt);
  }

  /// Spiders: mark the hero's spot and pounce on it.
  void _leap(double dt) {
    const windup = 0.5, flight = 0.35;
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > 130 || !canSeeTarget) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          aimAtTarget();
          _leapTo.setFrom(target!.position);
          enter(EnemyState.windup);
          game.addHazard(
            at: _leapTo,
            radius: 26,
            delay: windup * _tempo + flight,
            damage: damage,
            effect: type.effect,
            hot: 0xFFB8E060,
            cool: 0xFF4A7A2A,
          );
        } else {
          _circle(dt, 80);
        }
      case EnemyState.windup:
        if (stateTime >= windup * _tempo) {
          _leapFrom.setFrom(position);
          enter(EnemyState.act);
        }
      case EnemyState.act:
        final f = math.min(1.0, stateTime / flight);
        position.setFrom(_leapFrom + (_leapTo - _leapFrom) * f);
        if (f >= 1) enter(EnemyState.recover);
      case EnemyState.recover:
        _recover(0.7, 0.9 + _wobble * 0.7);
      default:
    }
  }

  /// Archers and cultists: keep their distance, aim (thin line), fire.
  void _kite(double dt) {
    final archer = type.effect == HitEffect.none;
    final windup = (archer ? 0.55 : 0.7) * _tempo;
    switch (state) {
      case EnemyState.approach:
        final dist = toTarget.length;
        final sees = canSeeTarget;
        if (!sees || dist > 210) {
          walkTo(target!.position, pace, dt);
        } else if (dist < 95) {
          if (!step(-toTarget, pace, dt)) _circle(dt, 95);
        } else {
          _circle(dt, 130);
        }
        if (sees && dist < 230 && cooldown <= 0) {
          aimAtTarget();
          enter(EnemyState.windup);
        }
      case EnemyState.windup:
        // Tracks the hero, then locks shortly before firing.
        if (stateTime < windup * 0.65) aimAtTarget();
        if (stateTime >= windup) {
          final a = math.atan2(aim.y, aim.x);
          if (archer) {
            shoot(a, 290, ShotKind.arrow);
          } else {
            for (var i = -1; i <= 1; i++) {
              shoot(a + i * 0.32, 125, ShotKind.orb);
            }
          }
          enter(EnemyState.recover);
        }
      case EnemyState.recover:
        _recover(0.4, (archer ? 1.1 : 1.6) + _wobble * 0.6);
      default:
    }
  }

  /// Wolves dash past the hero; boars charge until they hit a wall and
  /// knock themselves out.
  void _charge(double dt) {
    final boar = type.id == 'boar';
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > (boar ? 190 : 120) || !canSeeTarget) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          aimAtTarget();
          enter(EnemyState.windup);
        } else {
          _circle(dt, 90);
        }
      case EnemyState.windup:
        final w = (boar ? 0.7 : 0.4) * _tempo;
        if (stateTime < w * 0.7) aimAtTarget();
        if (stateTime >= w) enter(EnemyState.act);
      case EnemyState.act:
        runCharge(dt, boar ? 330 : 380, boar ? 1.0 : 0.32, stunOnWall: boar);
      case EnemyState.recover:
        _recover(boar ? 0.8 : 0.45, 0.8 + _wobble * 0.6);
      default:
    }
  }

  /// Shared by wolves, boars and bosses.
  @protected
  void runCharge(
    double dt,
    double speed,
    double duration, {
    bool stunOnWall = false,
  }) {
    final free = step(aim, speed, dt);
    if (_t % 0.05 < dt) {
      game.fx.burst(position, 0xFF8A7A68, count: 2, speed: 40, size: 4);
    }
    if (!_struck) _struck = hitAhead(radius + 4, math.pi);
    if (!free) {
      game.shake(stunOnWall ? 5 : 2);
      game.fx.burst(position, 0xFFA09080, count: 12);
      if (stunOnWall) {
        enter(EnemyState.stun);
        cooldown = 1.3;
      } else {
        enter(EnemyState.recover);
      }
    } else if (stateTime >= duration) {
      enter(EnemyState.recover);
    }
  }

  /// Imps: run in, light the fuse, take everyone with them.
  void _bomb(double dt) {
    switch (state) {
      case EnemyState.approach:
        walkTo(target!.position, pace, dt);
        if (toTarget.length < 36) enter(EnemyState.windup);
      case EnemyState.windup:
        step(toTarget, pace * 0.35, dt);
        if (stateTime >= 0.6 * _tempo) game.detonate(this);
      default:
        enter(EnemyState.approach);
    }
  }

  // ---- rendering ----

  static final _paint = Paint();
  static final _stroke = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    final c = Offset(radius, radius);
    _drawTelegraph(canvas, c);
    final frames = GameArt.ready
        ? GameArt.character(
            GameArt.enemySprites[type.id] ?? '',
            moving: _moving,
          )
        : null;
    if (frames == null) {
      canvas.drawCircle(c, radius, _paint..color = Color(type.color));
      return;
    }
    final feet = Offset(c.dx, c.dy + radius);
    final special = elite != EliteKind.none;
    GameArt.shadow(canvas, feet, radius);
    if (special) {
      _stroke
        ..color = Color(elite.color)
            .withAlpha(150 + (80 * math.sin(_t * 5)).round())
        ..strokeWidth = 2;
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: radius * 3, height: radius * 1.3),
        _stroke,
      );
    }

    final scale =
        type.radius *
        (isBoss ? 4 : 2.9) *
        (special ? 1.25 : 1) /
        frames.first.srcSize.x;
    var lift = 0.0, squash = 1.0, alpha = 255;
    Color? tint;
    switch (state) {
      case EnemyState.spawn:
        final f = math.min(1.0, stateTime / 0.55);
        alpha = (255 * f).round();
        tint = const Color(0xFF201028);
        squash = 0.4 + 0.6 * f;
      case EnemyState.windup:
        squash = 0.86 + 0.06 * math.sin(_t * 40);
        tint = (_t * 14).floor().isEven
            ? const Color(0x70FF3C28)
            : const Color(0x38FF3C28);
      case EnemyState.act when type.behavior == EnemyBehavior.leap:
        lift = 34 * math.sin(math.pi * math.min(1, stateTime / 0.35));
      case EnemyState.stun:
        tint = const Color(0x55A0A0FF);
      default:
    }
    if (special) tint ??= Color(elite.color).withAlpha(60);
    if (_hitFlash > 0) tint = const Color(0xE6FFFFFF);
    GameArt.drawAnim(
      canvas,
      frames,
      _t + _wobble,
      feet - Offset(0, lift),
      scale,
      flip: _flip,
      squash: squash,
      fps: _moving ? 11 : 6,
      tint: tint,
      alpha: alpha,
    );
    final top = feet.dy - frames.first.srcSize.y * scale - 6;
    if (state == EnemyState.stun) {
      _paint.color = const Color(0xFFFFE070);
      for (var i = 0; i < 3; i++) {
        final a = _t * 5 + i * 2.1;
        canvas.drawCircle(
          Offset(c.dx + math.cos(a) * 10, top + 4 + math.sin(a) * 3),
          2,
          _paint,
        );
      }
    }
    if (!isBoss && hp < maxHp) {
      final w = radius * 2.4, x = c.dx - w / 2;
      _paint.color = const Color(0xCC000000);
      canvas.drawRect(Rect.fromLTWH(x - 1, top - 1, w + 2, 5), _paint);
      _paint.color = Color(special ? elite.color : 0xFFC03A30);
      canvas.drawRect(
        Rect.fromLTWH(x, top, w * math.max(0, hp) / maxHp, 3),
        _paint,
      );
    }
  }

  /// Lines for shots and charges (circles on the floor are hazards).
  void _drawTelegraph(Canvas canvas, Offset c) {
    if (state != EnemyState.windup) return;
    final length = telegraphLength;
    if (length <= 0) return;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.atan2(aim.y, aim.x));
    _paint.color = Color.fromARGB(
      50 + (70 * math.min(1, stateTime * 1.6)).round(),
      240,
      60,
      40,
    );
    canvas.drawRect(
      type.behavior == EnemyBehavior.dash
          ? Rect.fromLTWH(0, -radius, length, radius * 2)
          : Rect.fromLTWH(radius, -1.2, length, 2.4),
      _paint,
    );
    canvas.restore();
  }

  /// Length of the warning line during a wind-up (0 = none).
  @protected
  double get telegraphLength => switch (type.behavior) {
    EnemyBehavior.kite => type.effect == HitEffect.none ? 260 : 0,
    EnemyBehavior.dash => type.id == 'boar' ? 220 : 125,
    _ => 0,
  };
}
