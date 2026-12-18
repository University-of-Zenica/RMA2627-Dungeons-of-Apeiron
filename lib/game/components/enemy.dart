import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart' show protected;

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../combat/bosses.dart';
import '../combat/enemy_types.dart';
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
    double partyScale = 1,
    this.mirror = false,
    this.elite = EliteKind.none,
    int? netId,
  }) : netId = netId ?? _nextId++,
       maxHp = CombatMath.scale(
         type.hp,
         difficulty * (elite == EliteKind.none ? 1 : 2.2) * partyScale,
       ),
       damage = CombatMath.scale(
         type.damage,
         CombatMath.damageDifficulty(difficulty) *
             (elite == EliteKind.none ? 1 : 1.2) *
             partyScale,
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

  /// Swings or charges left in the current chain.
  int _chain = 0;

  /// Monsters take their hue from the bundle's palette.
  late final int hue = game.monsterColor(type);

  bool get isSuperBoss => kSuperBossTypes.contains(type);
  bool get isBoss => kBossTypes.contains(type) || isSuperBoss;
  bool get isDead => hp <= 0;
  double get radius => type.radius;

  /// Multiplier for movement (raised by enraged bosses).
  @protected
  double get haste => 1;
  double get pace =>
      type.speed *
      (elite == EliteKind.frenzied ? 1.35 : 1) *
      (_chill > 0 ? (isBoss ? 0.8 : 0.5) : 1) *
      haste;
  double get _tempo => elite == EliteKind.frenzied ? 0.7 : 1;

  /// Is this enemy currently committing to an attack?
  bool get isAttacking => state == EnemyState.windup || state == EnemyState.act;

  Offset get _pos => Offset(position.x, position.y);

  @protected
  Vector2 get toTarget => (target?.position ?? game.player.position) - position;

  double _chill = 0;

  // Skill statuses (seconds left). Bosses shrug most of them off sooner.
  double _root = 0, _blind = 0, _confuse = 0, _mark = 0, _taunt = 0;
  Damageable? _taunter;

  double _prison = 0;

  /// Frozen by Glacial Prison: the next hero hit shatters the ice.
  bool get imprisoned => _prison > 0;

  void imprison(double seconds) {
    _prison = seconds;
    freeze(seconds);
  }

  /// The ice breaks (the caller deals the shatter damage).
  void shatter() => _prison = 0;

  double _resist(double s) => isBoss ? s * .4 : s;

  bool get isRooted => _root > 0;
  bool get isBlind => _blind > 0;
  bool get isConfused => _confuse > 0;
  bool get isMarked => _mark > 0;

  /// Held in place; can still attack.
  void root(double seconds) => _root = math.max(_root, _resist(seconds));

  /// Its attacks miss.
  void blind(double seconds) => _blind = math.max(_blind, _resist(seconds));

  /// Fights the nearest other monster instead.
  void confuse(double seconds) {
    if (isBoss) return;
    _confuse = math.max(_confuse, seconds);
  }

  /// Takes 35% more damage.
  void mark(double seconds) => _mark = math.max(_mark, seconds);

  /// Goes after [hero] only.
  void taunt(Damageable hero, double seconds) {
    _taunter = hero;
    _taunt = math.max(_taunt, seconds);
  }

  /// Slowed by cold for [seconds].
  void chill(double seconds) => _chill = math.max(_chill, seconds);

  /// Frozen stiff; bosses are only slowed.
  void freeze(double seconds) {
    chill(seconds);
    if (isBoss || isDead || state == EnemyState.spawn) return;
    enter(EnemyState.stun);
    cooldown = seconds;
  }

  /// White blink when struck.
  void flash() => _hitFlash = 0.12;

  /// Damage dealt to it; [knock] pushes it away from [from], [heavy] hits
  /// interrupt ordinary enemies mid-attack. Returns the HP lost.
  int hurt(int amount, {Vector2? from, double knock = 0, bool heavy = false}) {
    if (isDead) return 0;
    final steady = isBoss || type.steady || elite == EliteKind.stalwart;
    var factor =
        (elite == EliteKind.stalwart ? 0.7 : 1.0) * (isMarked ? 1.35 : 1);
    if (!heavy && from != null && blocks(from)) {
      factor *= 1 - type.guard;
      game.fx.text(position, 'Blocked', 0xFFB8C8E0, size: 9);
    }
    final dealt = math.max(1, (amount * factor).round());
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

  /// Shield up towards [from]? Attacking or being hit from behind opens it.
  bool blocks(Vector2 from) {
    if (type.guard <= 0 || state != EnemyState.approach) return false;
    final d = from - position;
    return d.length2 < 1 || d.normalized().dot(aim) > 0.2;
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
    if (isBlind || target is _Rival) return;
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
    if (isBlind) {
      game.fx.text(position, 'Miss', 0xFFB0B0C0, size: 9);
      return true;
    }
    final t = target;
    for (final h in t is _Rival ? [t] : game.heroes) {
      if (h.isDead) continue;
      final d = h.position - position;
      if (d.length > reach + Player.radius) continue;
      if (d.length > radius && d.normalized().dot(aim) < math.cos(halfArc)) {
        continue;
      }
      if (h.takeDamage(damage, effect: type.effect) && type.drain > 0) {
        mend((maxHp * type.drain).round());
      }
      any = true;
    }
    return any;
  }

  /// Regains health (vampires, shamans).
  void mend(int amount) {
    if (isDead || hp >= maxHp) return;
    hp = math.min(maxHp, hp + amount);
    game.fx
      ..burst(position, 0xFF70E080, count: 8, speed: 50, gravity: -90)
      ..text(position, '+$amount', 0xFF70E080, size: 10);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    stateTime += dt;
    _hitFlash = math.max(0, _hitFlash - dt);
    _chill = math.max(0, _chill - dt);
    _root = math.max(0, _root - dt);
    _blind = math.max(0, _blind - dt);
    _confuse = math.max(0, _confuse - dt);
    _mark = math.max(0, _mark - dt);
    _taunt = math.max(0, _taunt - dt);
    _prison = math.max(0, _prison - dt);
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
      // Bosses step out of the dark during their intro.
      if (isBoss && game.inScene) stateTime = game.reveal * 0.5;
      if (stateTime >= 0.55) enter(EnemyState.approach);
      return;
    }
    if (game.calm && !isBoss && (_t + _wobble) % 0.9 < dt) {
      game.fx.text(position, 'z', 0xFFB0B8D0, size: 10);
    }
    target = _taunt > 0 && !(_taunter?.isDead ?? true)
        ? _taunter
        : _confuse > 0
        ? (_rival() ?? game.nearestHero(position))
        : game.nearestHero(position);
    if (target == null || !game.roomActive || game.calm) return;
    cooldown = math.max(0, cooldown - dt);
    if (state == EnemyState.stun) {
      if (cooldown <= 0) {
        cooldown = 0.3;
        enter(EnemyState.approach);
      }
      return;
    }
    if (_root > 0) {
      final held = position.clone();
      think(dt);
      position.setFrom(held);
    } else {
      think(dt);
    }
  }

  /// Confused: the nearest other monster, as something to attack.
  Damageable? _rival() {
    Enemy? best;
    var bestD = double.infinity;
    for (final e in game.enemies) {
      if (e == this || e.isDead) continue;
      final d = e.position.distanceToSquared(position);
      if (d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return best == null ? null : _Rival(best);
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
      case EnemyBehavior.blink:
        _blink(dt);
      case EnemyBehavior.summon ||
          EnemyBehavior.heal ||
          EnemyBehavior.lob ||
          EnemyBehavior.turret:
        _cast(dt);
      case EnemyBehavior.slam:
        _slam(dt);
    }
  }

  void _recover(double seconds, double nextAttack) {
    if (stateTime < seconds * _tempo) return;
    cooldown = nextAttack * _tempo;
    enter(EnemyState.approach);
  }

  /// Fighters: close in, wind up, lunge with a swing (or several).
  void _melee(double dt) {
    final reach = type.reach;
    switch (state) {
      case EnemyState.approach:
        if (type.guard > 0) aimAtTarget();
        if (toTarget.length > reach + 4) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          aimAtTarget();
          _chain = type.swings;
          enter(EnemyState.windup);
        } else {
          _circle(dt, reach + 8);
        }
      case EnemyState.windup:
        _swingAfter(type.windup * (_chain < type.swings ? 0.55 : 1));
      case EnemyState.act:
        step(aim, 190, dt);
        if (!_struck) _struck = hitAhead(reach, 1.0);
        if (stateTime >= 0.14) {
          if (--_chain > 0) {
            aimAtTarget();
            enter(EnemyState.windup);
          } else {
            enter(EnemyState.recover);
          }
        }
      case EnemyState.recover:
        _recover(
          type.windup < 0.4 ? 0.35 : 0.5 + 0.12 * (type.swings - 1),
          0.5 + _wobble * 0.6,
        );
      default:
    }
  }

  void _swingAfter(double seconds) {
    if (stateTime < seconds * _tempo) return;
    enter(EnemyState.act);
    game.fx.slash(
      position,
      math.atan2(aim.y, aim.x),
      type.reach + 14,
      0.9,
      0xFFE8E0D0,
    );
  }

  /// Wraiths: vanish, appear behind the hero, strike after a beat.
  void _blink(double dt) {
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > 240) {
          walkTo(target!.position, pace, dt);
        } else {
          _circle(dt, 120);
        }
        if (toTarget.length < 260 && cooldown <= 0 && game.mayAttack(this)) {
          game.fx.burst(position, 0xFFB0B8E0, count: 16, speed: 80);
          final side = _wobble * 6.28 + _t;
          position.setFrom(
            game.openSpotNear(
              target!.position +
                  Vector2(math.cos(side), math.sin(side)) *
                      (type.reach + radius * 0.5),
              radius,
            ),
          );
          game.fx.burst(position, 0xFFB0B8E0, count: 16, speed: 80);
          aimAtTarget();
          _chain = 1;
          enter(EnemyState.windup);
        }
      case EnemyState.windup:
        _swingAfter(type.windup);
      case EnemyState.act:
        step(aim, 150, dt);
        if (!_struck) _struck = hitAhead(type.reach, 1.1);
        if (stateTime >= 0.14) enter(EnemyState.recover);
      case EnemyState.recover:
        _recover(0.8, 1.6 + _wobble);
      default:
    }
  }

  /// Golems: walk up and smash the ground around themselves.
  void _slam(double dt) {
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > type.reach * 0.7) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          enter(EnemyState.windup);
          game.addHazard(
            at: position,
            radius: type.reach,
            delay: type.windup * _tempo,
            damage: damage,
            effect: type.effect,
            hot: 0xFFD8C8A0,
            cool: 0xFF7A6A58,
          );
        }
      case EnemyState.windup:
        if (stateTime >= type.windup * _tempo) enter(EnemyState.recover);
      case EnemyState.recover:
        _recover(1.0, 0.8 + _wobble * 0.5);
      default:
        enter(EnemyState.approach);
    }
  }

  /// Casters that keep away: summoners, healers, bombardiers and turrets.
  void _cast(double dt) {
    final windup = type.windup * _tempo;
    switch (state) {
      case EnemyState.approach:
        final dist = toTarget.length;
        final drifts = type.behavior == EnemyBehavior.turret;
        if (dist > (drifts ? 120 : 200) || !canSeeTarget) {
          walkTo(target!.position, pace, dt);
        } else if (dist < (drifts ? 60 : 105)) {
          if (!step(-toTarget, pace, dt)) _circle(dt, 110);
        } else {
          _circle(dt, 140);
        }
        if (dist < 250 && canSeeTarget && cooldown <= 0) {
          aimAtTarget();
          enter(EnemyState.windup);
          if (type.behavior == EnemyBehavior.lob) _bombard();
        }
      case EnemyState.windup:
        if (stateTime < windup) return;
        switch (type.behavior) {
          case EnemyBehavior.summon when game.enemies.length < 9:
            game.summon(this, type.minion, 2);
          case EnemyBehavior.heal when _mendAllies():
            break;
          case EnemyBehavior.turret:
            for (var i = 0; i < type.shots; i++) {
              shoot(
                math.atan2(aim.y, aim.x) + i * math.pi * 2 / type.shots,
                type.shotSpeed,
                type.shot,
              );
            }
          case EnemyBehavior.lob:
            break;
          default:
            shoot(math.atan2(aim.y, aim.x), type.shotSpeed, type.shot);
        }
        enter(EnemyState.recover);
      case EnemyState.recover:
        _recover(0.45, switch (type.behavior) {
          EnemyBehavior.summon => 4.5 + _wobble,
          EnemyBehavior.heal => 2.4 + _wobble,
          _ => 1.6 + _wobble * 0.7,
        });
      default:
    }
  }

  bool _mendAllies() {
    var any = false;
    for (final e in game.enemies) {
      if (e.isDead || e.isBoss || e.hp >= e.maxHp) continue;
      if (e.position.distanceTo(position) > 170) continue;
      e.mend((e.maxHp * 0.22).round());
      any = true;
    }
    if (any) game.fx.ring(position, 170, 0xFF70E080, life: 0.5);
    return any;
  }

  /// Marks the hero's spot, then spots around it.
  void _bombard() {
    final (hot, cool) = type.effect == HitEffect.poison
        ? (0xFFB8E060, 0xFF4A7A2A)
        : (0xFFFF9A40, 0xFFB03018);
    for (var i = 0; i < type.shots; i++) {
      final a = _t * 3 + i * 2.4;
      game.addHazard(
        at:
            target!.position +
            Vector2(math.cos(a), math.sin(a)) * (i == 0 ? 0 : 52),
        radius: 32,
        delay: type.windup * _tempo + 0.4 + i * 0.14,
        damage: damage,
        effect: type.effect,
        hot: hot,
        cool: cool,
      );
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

  /// Lurkers and gargoyles: mark the hero's spot and pounce on it.
  void _leap(double dt) {
    final windup = type.windup;
    const flight = 0.35;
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
            radius: type.reach,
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

  /// Archers and casters: keep their distance, aim (thin line), fire.
  void _kite(double dt) {
    final windup = type.windup * _tempo;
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
          for (var i = 0; i < type.shots; i++) {
            shoot(
              a + (i - (type.shots - 1) / 2) * type.spread,
              type.shotSpeed,
              type.shot,
            );
          }
          enter(EnemyState.recover);
        }
      case EnemyState.recover:
        _recover(0.4, (type.shots == 1 ? 1.1 : 1.6) + _wobble * 0.6);
      default:
    }
  }

  /// Fiends dash past the hero, werewolves several times in a row; brutes
  /// charge until they hit a wall and knock themselves out.
  void _charge(double dt) {
    final range = math.min(190, type.dashSpeed * type.dashTime);
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > range || !canSeeTarget) {
          walkTo(target!.position, pace, dt);
        } else if (cooldown <= 0 && game.mayAttack(this)) {
          aimAtTarget();
          _chain = type.swings;
          enter(EnemyState.windup);
        } else {
          _circle(dt, 90);
        }
      case EnemyState.windup:
        final w = type.windup * _tempo * (_chain < type.swings ? 0.7 : 1);
        if (stateTime < w * 0.7) aimAtTarget();
        if (stateTime >= w) enter(EnemyState.act);
      case EnemyState.act:
        runCharge(dt, type.dashSpeed, type.dashTime, stunOnWall: type.wallStun);
        if (state == EnemyState.recover && --_chain > 0) {
          aimAtTarget();
          enter(EnemyState.windup);
        }
      case EnemyState.recover:
        _recover(
          type.wallStun ? 0.8 : 0.35 + 0.15 * type.swings,
          0.8 + _wobble * 0.6,
        );
      default:
    }
  }

  /// Shared by all chargers and bosses.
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
        if (stateTime >= type.windup * _tempo) game.detonate(this);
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
    _drawStatus(canvas, c);
    final frames = GameArt.ready
        ? GameArt.character(type.sprite, moving: _moving)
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
    var lift = 0.0, squash = 1.0, lean = 0.0, alpha = 255;
    if (frames.length == 1) {
      // Still artwork: hop and sway when walking, breathe when idle.
      final beat = (_t + _wobble) * (_moving ? 10 : 3);
      if (_moving) {
        lift = math.sin(beat).abs() * radius * 0.28;
        lean = math.sin(beat) * 0.09;
      }
      squash = 1 + math.sin(beat * (_moving ? 2 : 1)) * 0.035;
      if (state == EnemyState.act) lean = _flip ? -0.28 : 0.28;
    }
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
        lean = math.sin(_t * 12) * 0.12;
      default:
    }
    if (_chill > 0) tint ??= const Color(0x6088C0F0);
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
      recolor: hue,
      lean: lean,
      alpha: alpha,
    );
    if (type.guard > 0 && state == EnemyState.approach) {
      // The raised shield shows which side is covered.
      final a = math.atan2(aim.y, aim.x);
      _stroke
        ..color = const Color(0xB0C8D8F0)
        ..strokeWidth = 3;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius + 7),
        a - 0.8,
        1.6,
        false,
        _stroke,
      );
    }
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
      60 + (80 * math.min(1, stateTime * 1.6)).round(),
      255,
      64,
      44,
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
    EnemyBehavior.kite => type.shots == 1 ? 260 : 0,
    EnemyBehavior.dash => math.min(220, type.dashSpeed * type.dashTime + 5),
    _ => 0,
  };

  static final _pen = Paint()..isAntiAlias = false;

  /// Small pixel marks for skill statuses.
  void _drawStatus(Canvas canvas, Offset c) {
    final top = Offset(c.dx, c.dy - radius * (isBoss ? 2.6 : 1.9));
    final feet = Offset(c.dx, c.dy + radius);
    if (isRooted) {
      _pen.color = const Color(0xFF5E8A3A);
      for (var i = -2; i <= 2; i++) {
        final h = 4.0 + ((i + _t * 3).floor() % 3);
        canvas.drawRect(
          Rect.fromLTWH(feet.dx + i * radius * .45 - 1, feet.dy - h, 2, h),
          _pen,
        );
      }
    }
    if (imprisoned) {
      _pen.color = const Color(0x8890D0FF);
      canvas.drawRect(
        Rect.fromCenter(center: c, width: radius * 2.4, height: radius * 2.8),
        _pen,
      );
      _pen.color = const Color(0xCCE8F8FF);
      canvas.drawRect(
        Rect.fromLTWH(
          c.dx - radius * 1.2,
          c.dy - radius * 1.4,
          3,
          radius * 2.8,
        ),
        _pen,
      );
    }
    void pip(Offset at, int color) {
      _pen.color = Color(color);
      canvas.drawRect(Rect.fromCenter(center: at, width: 4, height: 4), _pen);
    }

    if (isConfused) {
      for (var i = 0; i < 3; i++) {
        final a = _t * 5 + i * math.pi * 2 / 3;
        pip(top + Offset(math.cos(a) * 9, math.sin(a) * 3), 0xFFFFE070);
      }
    }
    if (isBlind) {
      pip(top + const Offset(-4, 0), 0xFF303040);
      pip(top + const Offset(4, 0), 0xFF303040);
    }
    if (isMarked) pip(top + const Offset(0, -6), 0xFFFFD050);
    if (_taunt > 0) {
      _pen.color = const Color(0xFFE04030);
      canvas.drawRect(Rect.fromLTWH(top.dx - 1.5, top.dy - 10, 3, 6), _pen);
      canvas.drawRect(Rect.fromLTWH(top.dx - 1.5, top.dy - 2, 3, 3), _pen);
    }
  }
}

/// A monster seen as a target by a confused monster.
class _Rival implements Damageable {
  _Rival(this.enemy);
  final Enemy enemy;

  @override
  Vector2 get position => enemy.position;

  @override
  bool get isDead => enemy.isDead;

  @override
  bool takeDamage(int raw, {HitEffect effect = HitEffect.none}) {
    if (enemy.isDead) return false;
    enemy.game.strikeFromMonster(enemy, raw);
    return true;
  }
}
