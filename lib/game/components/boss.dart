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

  /// Blasts along a cross through the boss, then along the diagonals.
  cross,

  /// Rings of blasts spreading outwards.
  quake,

  /// A wall of blasts rolling across the room with one gap.
  sweep,

  /// Yanks the hero closer, then slams.
  hook,

  /// Three quick charges in a row.
  stampede,

  /// Shots raining inwards from all around the hero.
  cage,
}

typedef _M = BossMove;

/// What each boss does, in order, calm and after it enrages at half health.
/// Superbosses have a third list for their last quarter.
const kBossMoves = <String, List<List<BossMove>>>{
  'boss_warden': [
    [_M.slam, _M.charge, _M.summon, _M.charge],
    [_M.charge, _M.hook, _M.ringBurst, _M.charge, _M.summon],
  ],
  'boss_widow': [
    [_M.leap, _M.fan, _M.leap, _M.summon],
    [_M.leap, _M.leap, _M.leap, _M.ringBurst, _M.summon, _M.fan],
  ],
  'boss_archmage': [
    [_M.fan, _M.runes, _M.teleport, _M.spiral],
    [_M.teleport, _M.spiral, _M.cage, _M.runes, _M.teleport, _M.ringBurst],
  ],
  'boss_drake': [
    [_M.breath, _M.charge, _M.meteors],
    [_M.meteors, _M.breath, _M.charge, _M.sweep, _M.ringBurst],
  ],
  'boss_minotaur': [
    [_M.charge, _M.slam, _M.charge, _M.quake],
    [_M.stampede, _M.quake, _M.stampede, _M.slam],
  ],
  'boss_hydra': [
    [_M.fan, _M.breath, _M.fan, _M.summon],
    [_M.breath, _M.spiral, _M.fan, _M.sweep, _M.breath],
  ],
  'boss_stitched': [
    [_M.hook, _M.charge, _M.slam, _M.summon],
    [_M.hook, _M.quake, _M.leap, _M.hook, _M.ringBurst],
  ],
  'boss_treant': [
    [_M.runes, _M.quake, _M.summon, _M.fan],
    [_M.cross, _M.runes, _M.quake, _M.cage, _M.summon],
  ],
  'boss_sentinel': [
    [_M.cross, _M.fan, _M.slam, _M.sweep],
    [_M.sweep, _M.cross, _M.spiral, _M.cross, _M.ringBurst],
  ],
  'boss_butcher': [
    [_M.charge, _M.hook, _M.slam, _M.leap],
    [_M.stampede, _M.hook, _M.leap, _M.summon, _M.slam],
  ],
  'super_demon': [
    [_M.breath, _M.charge, _M.cross, _M.summon, _M.meteors],
    [_M.stampede, _M.meteors, _M.sweep, _M.breath, _M.quake],
    [_M.cross, _M.stampede, _M.meteors, _M.spiral, _M.sweep, _M.breath],
  ],
  'super_devil': [
    [_M.teleport, _M.ringBurst, _M.hook, _M.runes, _M.summon],
    [_M.teleport, _M.cage, _M.meteors, _M.hook, _M.cross],
    [_M.cage, _M.teleport, _M.spiral, _M.sweep, _M.cross, _M.meteors],
  ],
  'super_dragon': [
    [_M.breath, _M.leap, _M.fan, _M.sweep],
    [_M.leap, _M.breath, _M.ringBurst, _M.summon, _M.leap, _M.sweep],
    [_M.leap, _M.leap, _M.breath, _M.cage, _M.spiral, _M.sweep],
  ],
  'super_maw': [
    [_M.runes, _M.hook, _M.spiral, _M.summon],
    [_M.hook, _M.quake, _M.sweep, _M.spiral, _M.runes],
    [_M.cage, _M.hook, _M.quake, _M.spiral, _M.cross, _M.sweep],
  ],
  'super_king': [
    [_M.slam, _M.cross, _M.summon, _M.teleport, _M.ringBurst],
    [_M.stampede, _M.cross, _M.cage, _M.summon, _M.spiral],
    [_M.teleport, _M.stampede, _M.sweep, _M.cage, _M.quake, _M.spiral],
  ],
};

/// A boss: cycles through its move list, every move announced by a wind-up,
/// and gets faster with a new list at each threshold.
class Boss extends Enemy {
  Boss({
    required super.type,
    required super.start,
    super.difficulty,
    super.partyScale,
  });

  int _next = 0;
  int _fired = 0;
  int _charges = 0;

  /// 0 calm, 1 enraged, 2 desperate (superbosses only).
  int fury = 0;
  BossMove move = BossMove.slam;
  final Vector2 _from = Vector2.zero();
  final Vector2 _to = Vector2.zero();

  bool get enraged => fury > 0;
  double get _haste => const [1.0, 0.78, 0.68][fury];

  @override
  double get haste => const [1.0, 1.25, 1.4][fury];

  ShotKind get _shot => type.shot;

  bool get _charging => move == BossMove.charge || move == BossMove.stampede;

  @override
  double get telegraphLength => _charging ? 260 : 0;

  double get _aimAngle => math.atan2(aim.y, aim.x);

  double get _windup =>
      _haste *
      switch (move) {
        BossMove.charge => 0.75,
        BossMove.stampede => _charges == 0 ? 0.75 : 0.42,
        BossMove.slam => 0.8,
        BossMove.summon => 0.8,
        BossMove.leap => 0.5,
        BossMove.teleport => 0.3,
        BossMove.breath => 0.7,
        BossMove.hook => 0.65,
        _ => 0.55,
      };

  void _rage() {
    final share = hp / maxHp;
    final next = share < 0.25 && isSuperBoss
        ? 2
        : share < 0.5
        ? 1
        : 0;
    if (next <= fury) return;
    fury = next;
    _next = 0;
    game.fx
      ..ring(position, 130, 0xFFFF4030, life: 0.6, width: 10)
      ..text(
        position,
        next == 2 ? 'UNLEASHED' : 'ENRAGED',
        0xFFFF5040,
        size: 18,
      );
    game.shake(8);
  }

  @override
  void think(double dt) {
    _rage();
    switch (state) {
      case EnemyState.approach:
        if (toTarget.length > radius + 50) {
          walkTo(target!.position, pace, dt);
        }
        if (cooldown <= 0) _begin();
      case EnemyState.windup:
        if (_charging && stateTime < _windup * 0.7) aimAtTarget();
        if (stateTime >= _windup) {
          enter(EnemyState.act);
          _fired = 0;
        }
      case EnemyState.act:
        _act(dt);
        // Stampede: straight into the next charge, also off a wall.
        if (move == BossMove.stampede && state != EnemyState.act) {
          if (++_charges < 3) {
            aimAtTarget();
            enter(EnemyState.windup);
          }
        }
      case EnemyState.recover:
        if (stateTime >= 0.55 * _haste) {
          cooldown = 0.55 * _haste;
          enter(EnemyState.approach);
        }
      default:
    }
  }

  void _begin() {
    final lists = kBossMoves[type.id]!;
    final list = lists[math.min(fury, lists.length - 1)];
    move = list[_next++ % list.length];
    _charges = 0;
    // Too many helpers already: slam instead.
    if (move == BossMove.summon && game.enemies.length > 4) {
      move = BossMove.slam;
    }
    aimAtTarget();
    enter(EnemyState.windup);
    if (move == BossMove.slam) {
      _blast(position, radius + 68, _windup, power: 1.2);
    } else if (move == BossMove.leap) {
      _to.setFrom(target!.position);
      _blast(_to, radius + 38, _windup + 0.42);
    }
  }

  void _done() => enter(EnemyState.recover);

  (int, int) get _blastColors => switch (_shot) {
    ShotKind.venom => (0xFFB8E060, 0xFF4A7A2A),
    ShotKind.fire => (0xFFFF9A40, 0xFFB03018),
    _ => (0xFFD8B0FF, 0xFF7A3AB8),
  };

  void _blast(Vector2 at, double radius, double delay, {double power = 1}) {
    final (hot, cool) = _blastColors;
    game.addHazard(
      at: at,
      radius: radius,
      delay: delay,
      damage: (damage * power).round(),
      effect: type.effect,
      hot: hot,
      cool: cool,
    );
  }

  bool _inside(Vector2 p) =>
      p.x > 24 &&
      p.y > 24 &&
      p.x < game.room.width - 24 &&
      p.y < game.room.height - 24;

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
      case BossMove.stampede:
        runCharge(dt, 430, 0.62);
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
        game.summon(this, type.minion, enraged ? 3 : 2);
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
          _blast(target!.position, 36, 0.75);
        });
      case BossMove.meteors:
        _volley(enraged ? 14 : 9, 0.16, (n) {
          // Golden-angle scatter around the hero; every third is aimed.
          final r = n % 3 == 0 ? 0.0 : 45.0 + (n * 37) % 90;
          final a = n * 2.4 + hp;
          _blast(
            target!.position + Vector2(math.cos(a), math.sin(a)) * r,
            34,
            0.9,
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
      case BossMove.cross:
        _volley(enraged ? 3 : 2, 0.55, (n) {
          final turn = n.isOdd ? math.pi / 4 : 0.0;
          for (var arm = 0; arm < 4; arm++) {
            final a = turn + arm * math.pi / 2;
            final d = Vector2(math.cos(a), math.sin(a));
            for (var i = 0; i < 5; i++) {
              final at = position + d * (radius + 22 + i * 46);
              if (_inside(at)) _blast(at, 24, 0.75 + i * 0.05);
            }
          }
        });
      case BossMove.quake:
        _volley(enraged ? 4 : 3, 0.4, (n) {
          final r = radius + 24 + n * 48, count = 6 + n * 4;
          for (var i = 0; i < count; i++) {
            final a = (i + n * 0.5) * math.pi * 2 / count;
            final at = position + Vector2(math.cos(a), math.sin(a)) * r;
            if (_inside(at)) _blast(at, 25, 0.8, power: 0.9);
          }
        });
      case BossMove.sweep:
        // Rolls from the boss's side of the room towards the hero's.
        final across = game.room.width >= game.room.height;
        final long = across ? game.room.width : game.room.height;
        final wide = across ? game.room.height : game.room.width;
        final steps = (long / 58).floor();
        _volley(steps, 0.17, (n) {
          final forward = across ? aim.x >= 0 : aim.y >= 0;
          final k = (forward ? n : steps - 1 - n) * 58.0 + 40;
          final gap = wide / 2 + math.sin(hp * 1.3) * wide * 0.28;
          for (var w = 40.0; w < wide - 24; w += 50) {
            if ((w - gap).abs() < 62) continue;
            _blast(across ? Vector2(k, w) : Vector2(w, k), 25, 0.8);
          }
        });
      case BossMove.hook:
        game
          ..pullHeroes(position, radius + 46)
          ..shake(4);
        game.fx.ring(position, 240, 0xFFE0D0B0, from: 240, life: 0.3);
        move = BossMove.slam;
        enter(EnemyState.windup);
        _blast(position, radius + 68, _windup, power: 1.2);
      case BossMove.cage:
        _volley(enraged ? 3 : 2, 0.7, (n) {
          final at = target!.position.clone();
          for (var i = 0; i < 9; i++) {
            final a = i * math.pi * 2 / 9 + n * 0.4;
            final from = at + Vector2(math.cos(a), math.sin(a)) * 115;
            if (_inside(from)) _blast(from, 26, 0.8);
          }
          _blast(at, 38, 1.15);
        });
    }
  }
}
