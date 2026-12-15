import 'dart:math' as math;

import 'package:flame/components.dart';

import '../combat/enemy_types.dart';
import 'enemy.dart';

enum BossMove {
  charge,
  slam,
  ringBurst,
  fan,
  spiral,
  summon,
  leap,
  teleport,
  runes,
  meteors,
  breath,
}

/// What each boss does, in order, before and after it enrages at half health.
const kBossMoves = <String, (List<BossMove>, List<BossMove>)>{
  'boss_warden': (
    [BossMove.slam, BossMove.charge, BossMove.summon, BossMove.charge],
    [
      BossMove.charge,
      BossMove.charge,
      BossMove.slam,
      BossMove.ringBurst,
      BossMove.summon,
    ],
  ),
  'boss_widow': (
    [BossMove.leap, BossMove.fan, BossMove.leap, BossMove.summon],
    [
      BossMove.leap,
      BossMove.leap,
      BossMove.leap,
      BossMove.ringBurst,
      BossMove.summon,
      BossMove.fan,
    ],
  ),
  'boss_lich': (
    [BossMove.fan, BossMove.runes, BossMove.teleport, BossMove.spiral],
    [
      BossMove.teleport,
      BossMove.spiral,
      BossMove.runes,
      BossMove.teleport,
      BossMove.ringBurst,
      BossMove.summon,
    ],
  ),
  'boss_drake': (
    [BossMove.breath, BossMove.charge, BossMove.meteors],
    [
      BossMove.meteors,
      BossMove.breath,
      BossMove.charge,
      BossMove.charge,
      BossMove.ringBurst,
    ],
  ),
};

/// A boss: cycles through its move list, every move announced by a wind-up,
/// and gets faster with a new list at half health.
class Boss extends Enemy {
  Boss({required super.type, required super.start, super.difficulty});

  int _next = 0;
  int _fired = 0;
  bool enraged = false;
  BossMove move = BossMove.slam;
  final Vector2 _from = Vector2.zero();
  final Vector2 _to = Vector2.zero();

  double get _haste => enraged ? 0.75 : 1;

  @override
  double get haste => enraged ? 1.25 : 1;

  ShotKind get _shot => switch (type.id) {
    'boss_widow' => ShotKind.venom,
    'boss_drake' => ShotKind.fire,
    _ => ShotKind.orb,
  };

  @override
  double get telegraphLength => move == BossMove.charge ? 260 : 0;

  double get _aimAngle => math.atan2(aim.y, aim.x);

  double get _windup =>
      _haste *
      switch (move) {
        BossMove.charge => 0.75,
        BossMove.slam => 0.8,
        BossMove.summon => 0.8,
        BossMove.leap => 0.5,
        BossMove.teleport => 0.3,
        BossMove.breath => 0.7,
        _ => 0.55,
      };

  @override
  void think(double dt) {
    if (!enraged && hp < maxHp / 2) {
      enraged = true;
      _next = 0;
      game.fx
        ..ring(position, 130, 0xFFFF4030, life: 0.6, width: 10)
        ..text(position, 'ENRAGED', 0xFFFF5040, size: 18);
      game.shake(8);
    }
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > 70) walkTo(target!.position, pace, dt);
        if (cooldown <= 0) _begin();
      case EnemyState.windup:
        if (move == BossMove.charge && stateTime < _windup * 0.7) {
          aimAtTarget();
        }
        if (stateTime >= _windup) {
          enter(EnemyState.act);
          _fired = 0;
        }
      case EnemyState.act:
        _act(dt);
      case EnemyState.recover:
        if (stateTime >= 0.55 * _haste) {
          cooldown = 0.55 * _haste;
          enter(EnemyState.approach);
        }
      default:
    }
  }

  void _begin() {
    final (calm, angry) = kBossMoves[type.id]!;
    final list = enraged ? angry : calm;
    move = list[_next++ % list.length];
    // Too many helpers already: slam instead.
    if (move == BossMove.summon && game.enemies.length > 4) {
      move = BossMove.slam;
    }
    aimAtTarget();
    enter(EnemyState.windup);
    if (move == BossMove.slam) {
      game.addHazard(
        at: position,
        radius: 88,
        delay: _windup,
        damage: (damage * 1.2).round(),
        effect: type.effect,
      );
    } else if (move == BossMove.leap) {
      _to.setFrom(target!.position);
      game.addHazard(
        at: _to,
        radius: 58,
        delay: _windup + 0.42,
        damage: damage,
        effect: type.effect,
        hot: 0xFFB8E060,
        cool: 0xFF4A7A2A,
      );
    }
  }

  void _done() => enter(EnemyState.recover);

  /// Runs [shot] [count] times, every [every] seconds, then ends the move.
  void _volley(int count, double every, void Function(int) shot) {
    while (_fired < count && stateTime >= _fired * every) {
      shot(_fired++);
    }
    if (_fired >= count) _done();
  }

  void _act(double dt) {
    switch (move) {
      case BossMove.charge:
        runCharge(dt, enraged ? 400 : 340, 1.1, stunOnWall: !enraged);
      case BossMove.slam:
        if (enraged) {
          for (var i = 0; i < 8; i++) {
            shoot(i * math.pi / 4, 130, _shot, power: 0.6);
          }
        }
        _done();
      case BossMove.ringBurst:
        // Every second ring fills the gaps of the first.
        _volley(enraged ? 3 : 2, 0.45, (n) {
          for (var i = 0; i < 14; i++) {
            shoot((i + n * 0.5) * math.pi / 7, 130, _shot, power: 0.6);
          }
        });
      case BossMove.fan:
        _volley(3, 0.35, (n) {
          aimAtTarget();
          for (var i = -2; i <= 2; i++) {
            shoot(_aimAngle + i * 0.2, 185, _shot, power: 0.6);
          }
        });
      case BossMove.spiral:
        _volley(enraged ? 26 : 18, 0.11, (n) {
          for (var arm = 0; arm < 3; arm++) {
            shoot(n * 0.21 + arm * math.pi * 2 / 3, 140, _shot, power: 0.6);
          }
        });
      case BossMove.summon:
        game.summon(this, switch (type.id) {
          'boss_widow' => 'spider',
          'boss_lich' => 'cultist',
          _ => 'skeleton',
        }, enraged ? 3 : 2);
        _done();
      case BossMove.leap:
        if (_fired == 0) {
          _from.setFrom(position);
          _fired = 1;
        }
        final f = math.min(1.0, stateTime / 0.42);
        position.setFrom(_from + (_to - _from) * f);
        // A wide body may land against a wall: nudge it back inside.
        if (f >= 1) {
          position.setFrom(game.openSpotNear(_to, radius));
          _done();
        }
      case BossMove.teleport:
        game.fx.burst(position, 0xFFB080F0, count: 24, speed: 140);
        position.setFrom(
          game.openSpotNear(
            target!.position +
                (Vector2(math.cos(hp * 1.7), math.sin(hp * 1.7)) * 140),
            radius,
          ),
        );
        game.fx
          ..burst(position, 0xFFB080F0, count: 24, speed: 140)
          ..ring(position, 50, 0xFFB080F0);
        move = BossMove.fan;
        enter(EnemyState.windup);
      case BossMove.runes:
        _volley(enraged ? 6 : 4, 0.32, (n) {
          game.addHazard(
            at: target!.position,
            radius: 36,
            delay: 0.75,
            damage: damage,
            effect: type.effect,
            hot: 0xFFD8B0FF,
            cool: 0xFF7A3AB8,
          );
        });
      case BossMove.meteors:
        _volley(enraged ? 14 : 9, 0.16, (n) {
          // Golden-angle scatter around the hero; every third is aimed.
          final r = n % 3 == 0 ? 0.0 : 45.0 + (n * 37) % 90;
          final a = n * 2.4 + hp;
          game.addHazard(
            at: target!.position + Vector2(math.cos(a), math.sin(a)) * r,
            radius: 34,
            delay: 0.9,
            damage: damage,
          );
        });
      case BossMove.breath:
        _volley(enraged ? 24 : 17, 0.07, (n) {
          // Sweeps slowly after the hero; run around it.
          final want = toTarget.normalized();
          aim
            ..add(want * 0.09)
            ..normalize();
          shoot(_aimAngle + math.sin(n * 1.9) * 0.32, 230, _shot, power: 0.55);
        });
    }
  }
}
