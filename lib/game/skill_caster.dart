import 'dart:math' as math;

import 'package:flame/components.dart';

import 'apeiron_game.dart';
import 'art/sfx.dart';
import 'combat/attack_style.dart';
import 'combat/progression.dart';
import 'combat/skills.dart';
import 'combat/upgrades.dart';
import 'components/enemy.dart';
import 'components/pickup.dart';
import 'components/player.dart';
import 'components/projectile.dart';
import 'components/skill_fx.dart';

/// What a skill does to a monster besides damage. Applied by the host; a
/// guest sends it there.
enum SkillStatus { root, blind, confuse, mark, taunt, freeze, chill, imprison }

/// Runs weapon skills and class moves. The hero who cast it does the real
/// thing; partners replay the same cast as an echo, which shows everything
/// but deals no damage (the caster's hits reach the host on their own).
/// Effects that help heroes (heals, cleansing, revives) work on whoever
/// stands in them, on each player's own screen.
class SkillCaster {
  SkillCaster(this.game);

  final ApeironGame game;

  // ---- one cast ----------------------------------------------------------

  late PositionComponent _who;
  late Vector2 _aim;
  late bool _echo;
  late int _level;
  late WeaponTrait _trait;
  late MoveTuning _tune;

  /// A node of the caster's weapon tree is bought. Partners' echoes show
  /// everything.
  bool _has(TreeSlot s) => _echo || game.weaponHas(s);
  bool get _s1 => _has(TreeSlot.skill1);
  bool get _s2 => _has(TreeSlot.skill2);
  bool get _cr => _has(TreeSlot.crown);

  Player get _me => game.player;
  Vector2 get _at => _who.position.clone();

  void cast(
    Skill skill, {
    required PositionComponent who,
    required Vector2 aim,
    required int level,
    bool echo = false,
  }) {
    _who = who;
    _aim = aim.length2 > 0 ? aim.normalized() : Vector2(1, 0);
    _echo = echo;
    _level = level;
    final p = skillPower(skill, level);
    _run(skill, p);
  }

  void move(
    ClassMove move, {
    required PositionComponent who,
    required Vector2 dir,
    required WeaponTrait trait,
    bool echo = false,
    MoveTuning? tuning,
  }) {
    _who = who;
    _aim = dir.length2 > 0 ? dir.normalized() : Vector2(1, 0);
    _echo = echo;
    _trait = trait;
    _tune = echo || tuning == null ? MoveTuning(move, kRootDepth) : tuning;
    _runMove(move);
  }

  // ---- helpers -----------------------------------------------------------

  int _dmg(double power) => _echo ? 0 : game.rollDamage(power);

  void _hit(
    Enemy e,
    double power, {
    double knock = 120,
    bool heavy = false,
    WeaponTrait trait = WeaponTrait.none,
    Vector2? from,
  }) {
    if (_echo || e.isDead) return;
    game.strike(
      e,
      game.rollDamage(power),
      from: from ?? _at,
      knock: knock,
      heavy: heavy,
      trait: trait,
    );
  }

  void _status(Enemy e, SkillStatus s, double seconds) {
    if (_echo || e.isDead) return;
    game.applySkillStatus(e, s, seconds);
  }

  /// Something good for the local hero, if they stand within [radius].
  void _ally(Vector2 at, double radius, void Function(Player p) f) {
    if (_me.isDead) return;
    if (_me.position.distanceTo(at) <= radius) f(_me);
  }

  Iterable<Enemy> _near(Vector2 at, double r) => game.enemies
      .where((e) => !e.isDead && e.position.distanceTo(at) <= r + e.type.radius)
      .toList();

  Enemy? _nearest(Vector2 at, double r) {
    Enemy? best;
    var bestD = r;
    for (final e in game.enemies) {
      final d = e.position.distanceTo(at);
      if (!e.isDead && d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return best;
  }

  /// Enemies in a cone ahead.
  Iterable<Enemy> _cone(double reach, double halfArc) {
    final at = _at;
    return game.enemies.where((e) {
      if (e.isDead) return false;
      final d = e.position - at;
      if (d.length > reach + e.type.radius) return false;
      return d.length < 20 || d.normalized().dot(_aim) >= math.cos(halfArc);
    }).toList();
  }

  /// The nearest enemy's spot, or a point ahead.
  Vector2 _spot(double range, double ahead) =>
      _nearest(_at, range)?.position.clone() ?? _at + _aim * ahead;

  void _shot(
    HeroShotKind kind,
    Vector2 from,
    Vector2 velocity,
    double power, {
    double life = 1.1,
    double knock = 120,
    bool heavy = false,
    double blast = 0,
    int pierce = 0,
    WeaponTrait trait = WeaponTrait.none,
    double homing = 0,
    PositionComponent? returnTo,
    void Function(Enemy e)? onHit,
    void Function(Vector2 at)? onEnd,
    double zapEvery = 0,
    void Function(Vector2 at)? onZap,
  }) {
    final echo = _echo;
    game.world.add(
      HeroShot(
        start: from,
        velocity: velocity,
        damage: _dmg(power),
        kind: kind,
        life: life,
        knock: knock,
        heavy: heavy,
        blast: blast,
        pierce: pierce,
        trait: trait,
        homing: homing,
        returnTo: returnTo,
        onHit: echo ? null : onHit,
        onEnd: onEnd,
        zapEvery: zapEvery,
        onZap: onZap,
        ghost: echo,
      ),
    );
  }

  /// Something that happens after [seconds] (or every [tick] while it
  /// lasts), tied to a zone that draws nothing.
  void _later(double seconds, void Function() f) => game.world.add(
    SkillZone(
      at: _at,
      radius: 0,
      life: 0.01,
      look: ZoneLook.none,
      delay: seconds,
      onLand: (_) => f(),
    ),
  );

  // ---- weapon skills -----------------------------------------------------

  void _run(Skill s, double p) {
    final fx = game.fx, at = _at, echo = _echo;
    final angle = math.atan2(_aim.y, _aim.x);
    switch (s) {
      // Warrior.
      case Skill.whirlwind:
        if (!echo) {
          game.startWhirlwind(
            p,
            spins: _s2 ? 3 : (_s1 ? 2 : 1),
            reach: _s2 ? s.range : s.range * .8,
            heals: _cr,
          );
        } else {
          for (var i = 0; i < 3; i++) {
            fx.slash(at, i * math.pi * 2 / 3, s.range, 1.2, 0xFFE8F0FF);
          }
        }
      case Skill.reapingCut:
        fx
          ..slash(at, angle, s.range, 1.3, 0xFFFF8070)
          ..slash(at, angle, s.range * .8, 1.1, 0xFFFFE0D0, flip: true);
        Sfx.play('swing');
        for (final e in _cone(s.range, 1.3)) {
          _hit(
            e,
            p,
            knock: 160,
            trait: _s1 ? WeaponTrait.burn : WeaponTrait.none,
          );
        }
        if (!echo && _s2) game.reapUntil = game.clock + 3;
      case Skill.hurlAxe:
        if (!echo) game.fists = true;
        _shot(
          HeroShotKind.axe,
          at + _aim * 12,
          _aim * 380,
          p,
          life: s.range / 380 * (_s1 ? 2 : 1) * (_s2 ? 1 : .72),
          pierce: 99,
          knock: 140,
          returnTo: _s1 ? _who : null,
          onEnd: echo
              ? null
              : (_) {
                  game.fists = false;
                  if (_s1 && _cr) game.doubleNextHit = true;
                },
        );
        Sfx.play('swing');
      case Skill.gnash:
        final grind = _s1 ? 2.0 : 1.0, bite = _s2, teeth = _cr;
        if (!echo) _me.plant(grind, .35);
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: grind,
            look: ZoneLook.none,
            tick: .25,
            followed: _who,
            onUpdate: (z, _) {},
            onTick: (_) {
              final a = math.atan2(_aim.y, _aim.x);
              fx
                ..burst(
                  _who.position + _aim * 30,
                  0xFFFFD080,
                  count: 6,
                  speed: 160,
                  angle: a,
                )
                ..slash(_who.position, a, s.range, .9, 0xFFE8E0D0);
              if (!echo) {
                for (final e in _cone(s.range, .9)) {
                  _hit(
                    e,
                    p,
                    knock: 30,
                    trait: teeth ? WeaponTrait.burn : WeaponTrait.none,
                  );
                  if (bite) _status(e, SkillStatus.chill, .5);
                }
              }
              Sfx.play('hit', volume: .3);
            },
          ),
        );
      case Skill.riposte:
        if (!echo) {
          _me.parry(.6);
          game.riposte = _s1 ? p : p / 2;
        }
        fx.ring(at, 26, 0xFFFFFFFF, life: .3, width: 3);
      case Skill.bloodPact:
        if (!echo) {
          final paid = (_me.hp * .2).round();
          final time = _s1 ? 6.0 : 4.0;
          _me
            ..pay(paid)
            ..enrage(_s1 ? p : 1 + (p - 1) * .6, time);
          game
            ..pactUntil = game.clock + time
            ..pactHeals = _s2
            ..pactRefund = _cr ? paid : 0;
        }
        fx
          ..ring(at, 60, 0xFFD02030, life: .6, width: 8)
          ..burst(at, 0xFFB01020, count: 24, speed: 140, gravity: 80);
        Sfx.play('ability');
      case Skill.solarVerdict:
        final to = _spot(200, 80);
        final fire = _s1, blind = _s2;
        if (!echo) game.leap(to, .4);
        if (_cr) {
          game.world.add(
            SkillZone(
              at: at,
              to: to,
              radius: 14,
              life: 2.5,
              look: ZoneLook.fire,
              tick: .4,
              onTick: (inside) {
                for (final e in inside) {
                  _hit(e, p * .12, knock: 0, trait: WeaponTrait.burn);
                }
              },
            ),
          );
        }
        game.world.add(
          SkillZone(
            at: to,
            radius: s.range,
            life: .9,
            look: ZoneLook.fire,
            delay: .4,
            onLand: (c) {
              fx
                ..explosion(c, s.range, 0xFFFFE080, 0xFFE06010)
                ..ring(c, s.range, 0xFFFFF0A0, width: 10);
              game.shake(7);
              Sfx.play('boom');
              for (final e in _near(c, s.range)) {
                _hit(
                  e,
                  p,
                  knock: 300,
                  heavy: true,
                  trait: fire ? WeaponTrait.burn : WeaponTrait.none,
                  from: c,
                );
                if (blind && e.position.distanceTo(c) < 50) {
                  _status(e, SkillStatus.blind, 2.5);
                }
              }
            },
          ),
        );

      // Tank.
      case Skill.shieldWall:
        if (!echo) {
          _me.shield(_s1 ? p : p / 2);
          if (_s2) game.shockwave(s.range, .8);
          if (_cr) _me.heal((_me.maxHp * .1).round());
        }
        fx.ring(at, s.range, 0xFFB8DCFF, width: 9);
        game.shake(4);
      case Skill.toll:
        fx
          ..ring(at, s.range, 0xFFFFE070, width: 8)
          ..ring(at, s.range * .6, 0xFFFFF4C0, life: .5);
        Sfx.play('door');
        game.shake(4);
        if (!echo && _s2) _me.toughen(4);
        for (final e in _near(at, s.range)) {
          _hit(e, p, knock: 200);
          _status(e, SkillStatus.freeze, .5);
          if (_s1) _status(e, SkillStatus.taunt, 4);
          if (_cr) _status(e, SkillStatus.mark, 4);
        }
      case Skill.bury:
        Sfx.play('boom', volume: .6);
        game.shake(5);
        game.world.add(
          SkillZone(
            at: at + _aim * 20,
            to: at + _aim * s.range,
            radius: 22,
            life: .8,
            look: ZoneLook.crack,
          ),
        );
        for (final e in _cone(s.range, _s2 ? 1.1 : .7)) {
          _hit(
            e,
            p,
            knock: 0,
            trait: _cr ? WeaponTrait.burn : WeaponTrait.none,
          );
          _status(e, SkillStatus.root, _s1 ? 1.5 : .75);
          fx.burst(e.position, 0xFF6A5040, count: 8, speed: 60);
        }
      case Skill.dropAnvil:
        final to = _spot(220, 90);
        final stands = _s1, heavy = _s2 ? p : p * .6, stun = _cr;
        game.world.add(
          SkillZone(
            at: to,
            radius: s.range,
            life: stands ? 5 : 1.3,
            look: ZoneLook.anvil,
            delay: 1,
            onLand: (c) {
              fx
                ..burst(c, 0xFF9A8A78, count: 26, speed: 220, size: 5)
                ..ring(c, s.range, 0xFFE8D8A8, width: 8);
              game.shake(8);
              Sfx.play('boom');
              for (final e in _near(c, s.range)) {
                _hit(e, heavy, knock: 380, heavy: true, from: c);
                if (stun) _status(e, SkillStatus.freeze, 1);
              }
            },
            onUpdate: (z, _) {
              if (stands) blockShots(game, z, 22);
            },
          ),
        );
      case Skill.devour:
        final e = _nearest(at, s.range);
        if (e == null) {
          fx.text(at, 'Nothing to seize', 0xFFB0A090, size: 10);
          break;
        }
        fx
          ..burst(e.position, 0xFF801020, count: 22, speed: 150)
          ..text(e.position - Vector2(0, 14), 'Devour', 0xFFE04040, size: 12);
        Sfx.play('kill');
        if (!echo) {
          final boss = e.isBoss;
          final f = _s1 ? 1.0 : .5;
          _hit(e, (boss ? p * .6 : p) * f, knock: 260, heavy: true);
          if (_s2) {
            _me.heal(
              (_me.maxHp * (boss ? .04 : (e.isDead ? .1 : .05))).round(),
            );
          }
          if (_cr && e.isDead) _me.toughen(3);
        }
      case Skill.moonswing:
        final night = _s1 ? 3.0 : 1.5, gravity = _s2;
        if (!echo) {
          _me
            ..plant(night, .5)
            ..spin(night);
          if (_cr) _me.toughen(night);
        }
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: night,
            look: ZoneLook.none,
            tick: .25,
            followed: _who,
            onUpdate: (z, dt) {
              if (echo || game.isGuest || !gravity) return;
              for (final e in _near(_who.position, 150)) {
                if (e.isBoss) continue;
                final d = _who.position - e.position;
                if (d.length > 30) {
                  e.position.addScaled(d.normalized(), 60 * dt);
                }
              }
            },
            onTick: (_) {
              fx.slash(_who.position, game.clock * 9, s.range, 1.6, 0xFFE8F0FF);
              for (final e in _near(_who.position, s.range)) {
                _hit(e, p, knock: 60);
              }
            },
          ),
        );
      case Skill.faultLine:
        game.shake(6);
        Sfx.play('boom');
        final heave = _s1;
        game.world.add(
          SkillZone(
            at: at + _aim * 20,
            to: at + _aim * s.range,
            radius: 16,
            life: _s2 ? 4 : .8,
            look: ZoneLook.crack,
            onLand: (_) {},
            onTick: _s2
                ? (inside) {
                    for (final e in inside) {
                      _hit(e, p * .12, knock: 0, trait: WeaponTrait.chill);
                    }
                  }
                : null,
          ),
        );
        for (final e in game.enemies.toList()) {
          final z = SkillZone(
            at: at + _aim * 20,
            to: at + _aim * s.range,
            radius: 16,
            life: 0,
            look: ZoneLook.none,
          );
          if (!z.covers(e.position, e.type.radius)) continue;
          _hit(e, p, knock: 0, heavy: heave, trait: WeaponTrait.chill);
          if (heave) _status(e, SkillStatus.freeze, 1);
          fx.burst(e.position, 0xFFB8E0FF, count: 10, speed: 120, gravity: 200);
        }

      // Archer.
      case Skill.multishot:
        final count = _s1 ? 4 + skillRank(_level) : 3;
        for (var i = 0; i < count; i++) {
          final d = angle + (i - (count - 1) / 2) * 0.14;
          _shot(
            HeroShotKind.arrow,
            at + _aim * 12,
            Vector2(math.cos(d), math.sin(d)) * 450,
            p,
            knock: _s2 ? 180 : 60,
            heavy: _s2,
            pierce: _s2 ? 1 : 0,
          );
        }
        if (!echo && _cr) _me.quickShots = 3;
        game.shake(2);
      case Skill.pinningShot:
        _shot(
          HeroShotKind.arrow,
          at + _aim * 12,
          _aim * 620,
          p,
          heavy: true,
          knock: 60,
          pierce: _cr ? 2 : 0,
          onHit: (e) {
            _status(e, _s1 ? SkillStatus.root : SkillStatus.chill, 2);
            if (_s2) _status(e, SkillStatus.mark, 3);
            fx.burst(e.position, 0xFFE8D8B0, count: 8, speed: 80);
          },
        );
        Sfx.play('swing');
      case Skill.deadeye:
        final draw = _s2 ? .6 : 1.2, line = _s1, mark = _cr;
        if (!echo) _me.plant(draw, 0);
        fx.ring(at + _aim * 14, 12, 0xFFFFF0C0, life: draw, width: 2);
        _later(draw, () {
          _shot(
            HeroShotKind.arrow,
            _who.position + _aim * 14,
            _aim * 900,
            p,
            life: s.range / 900,
            heavy: true,
            pierce: line ? 99 : 0,
            knock: 250,
            onHit: mark ? (e) => _status(e, SkillStatus.mark, 4) : null,
          );
          fx.burst(_who.position + _aim * 16, 0xFFFFF0C0, count: 10);
          Sfx.play('swing');
          game.shake(3);
        });
      case Skill.arrowRain:
        game.world.add(
          SkillZone(
            at: _spot(260, 140),
            radius: _s2 ? s.range : s.range * .7,
            life: _s1 ? 2 : 1,
            look: ZoneLook.rain,
            tick: .2,
            delay: .25,
            onTick: (inside) {
              for (final e in inside) {
                _hit(e, p, knock: 20);
                if (_cr) _status(e, SkillStatus.chill, .4);
              }
            },
          ),
        );
      case Skill.phoenixArrow:
        _shot(
          HeroShotKind.phoenix,
          at + _aim * 14,
          _aim * 420,
          p,
          blast: _s2 ? s.range : s.range * .65,
          heavy: true,
          knock: 300,
          trait: WeaponTrait.burn,
          onEnd: (c) {
            if (!_s1) return;
            final heat = _cr ? .12 : .06;
            game.world.add(
              SkillZone(
                at: c,
                radius: 60,
                life: 3,
                look: ZoneLook.fire,
                tick: .4,
                onTick: (inside) {
                  for (final e in inside) {
                    _hit(e, p * heat, knock: 0, trait: WeaponTrait.burn);
                  }
                },
              ),
            );
          },
        );
      case Skill.winterSnare:
        final spot = _spot(160, 60);
        for (final off in [
          Vector2.zero(),
          if (_cr) Vector2(-_aim.y, _aim.x) * 50,
        ]) {
          _snare(s, p, spot + off, freeze: _s1, shatter: _s2);
        }
      case Skill.thunderhead:
        final two = _cr, reach = _s2 ? s.range : s.range * .7;
        game.world.add(
          StormCloud(
            anchor0: _who,
            life: _s1 ? 5 : 3,
            onStrike: (from) {
              final list = _near(_who.position, reach).toList();
              if (list.isEmpty) return;
              final first = (game.clock * 10).floor();
              for (var k = 0; k < (two ? 2 : 1) && k < list.length; k++) {
                final e = list[(first + k) % list.length];
                fx.bolt(from, e.position, 0xFFFFF4A0);
                _hit(e, p, knock: 40, trait: WeaponTrait.chain);
              }
              Sfx.play('hit', volume: .4);
            },
          ),
        );
      case Skill.fireball:
        _shot(
          HeroShotKind.fireball,
          at + _aim * 16,
          _aim * (_s2 ? 270.0 : 200.0),
          p,
          knock: 320,
          heavy: true,
          blast: _s1 ? s.range : s.range * .7,
          trait: _cr ? WeaponTrait.burn : WeaponTrait.none,
        );
      case Skill.wispSwarm:
        final n = _s1 ? 5 : 3, mana = _cr && !echo;
        for (var i = 0; i < n; i++) {
          final d = angle + (i - (n - 1) / 2) * .5;
          _shot(
            HeroShotKind.wisp,
            at + _aim * 10,
            Vector2(math.cos(d), math.sin(d)) * 170,
            p,
            life: _s2 ? 3 : 2,
            knock: 40,
            homing: 5,
            onHit: mana ? (_) => _me.restoreMp(2) : null,
          );
        }
      case Skill.wallOfFlame:
        final c = at + _aim * s.range;
        final side = Vector2(-_aim.y, _aim.x) * (_s1 ? 85 : 50);
        game.world.add(
          SkillZone(
            at: c - side,
            to: c + side,
            radius: 13,
            life: _s2 ? 4 : 2.5,
            look: ZoneLook.fire,
            tick: .33,
            onTick: (inside) {
              for (final e in inside) {
                _hit(e, p, knock: 0, trait: WeaponTrait.burn);
              }
            },
          ),
        );
        Sfx.play('boom', volume: .4);
      case Skill.glacialPrison:
        final e = _nearest(at, s.range);
        if (e == null) break;
        fx
          ..bolt(at, e.position, 0xFFB8E0FF)
          ..burst(e.position, 0xFFE8F8FF, count: 18, speed: 100);
        if (!echo) {
          game
            ..prisonPower = p
            ..prisonShatters = _s2
            ..prisonFrost = _cr;
        }
        _status(e, SkillStatus.imprison, _s1 ? 3 : 1.5);
      case Skill.mirrorSelf:
        final casts = _s1, image = _s2 ? 5.0 : 3.0;
        final decoy = MirrorDecoy(
          at: at + Vector2(-_aim.y, _aim.x) * 26,
          hp: (_me.maxHp * .4).round(),
          life: image,
          sprite: game.spriteOf(_who),
          onCast: (from) {
            if (!casts) return;
            final e = _nearest(from, s.range);
            if (e == null) return;
            _shot(
              HeroShotKind.arcane,
              from,
              (e.position - from).normalized() * 330,
              p,
              knock: 60,
            );
          },
        );
        game.decoys.add(decoy);
        game.world.add(decoy);
        fx.burst(decoy.position, 0xFFB8D0FF, count: 18, speed: 120);
        if (_cr) {
          _later(image, () => _blast(decoy.position, 60, p, 0xFFB8C8FF));
        }
      case Skill.ballLightning:
        final field = _s1 ? s.range : s.range * .7;
        _shot(
          HeroShotKind.orb,
          at + _aim * 16,
          _aim * (_s2 ? 70.0 : 110.0),
          p,
          life: _s2 ? 4 : 2.5,
          pierce: 99,
          knock: 20,
          zapEvery: .3,
          onZap: (c) {
            var n = 0;
            for (final e in _near(c, field)) {
              if (n++ >= 2) break;
              fx.bolt(c, e.position, 0xFFD8E4FF);
              _hit(e, p, knock: 30, trait: WeaponTrait.chain);
            }
          },
          onEnd: _cr ? (c) => _blast(c, 60, p * 1.5, 0xFFD8E4FF) : null,
        );
      case Skill.starfall:
        final star = _s1 ? p : p * .6;
        final spot = _spot(260, 140);
        _star(s, star, spot, s.range, _s2 ? 1.2 : 2.4);
        if (_cr) {
          for (var i = 0; i < 3; i++) {
            final a = angle + i * math.pi * 2 / 3;
            _star(
              s,
              star * .4,
              spot + Vector2(math.cos(a), math.sin(a)) * 70,
              s.range * .5,
              (_s2 ? 1.2 : 2.4) + .3 + i * .2,
            );
          }
        }
      case Skill.healingAura:
        if (!echo) {
          _me.heal((_me.maxHp * (_s2 ? p : p * .6)).round());
          if (_s1) game.shockwave(s.range, 1.5);
          if (_cr) _me.cure(1);
        }
        fx
          ..ring(at, s.range, 0xFFFFE890, life: 0.6, width: 10)
          ..ring(at, 60, 0xFF8CE88C, life: 0.5)
          ..burst(
            at,
            0xFFB8F0A0,
            count: 30,
            speed: 120,
            life: 1,
            gravity: -120,
          );
      case Skill.incense:
        final confuse = _s1, myrrh = _cr;
        final r = _s2 ? s.range : s.range * .7;
        game.world.add(
          SkillZone(
            at: at,
            radius: r,
            life: _s2 ? 5 : 3.5,
            look: ZoneLook.incense,
            tick: .3,
            onTick: (inside) {
              for (final e in inside) {
                _status(e, SkillStatus.chill, .6);
                if (confuse) _status(e, SkillStatus.confuse, .6);
              }
              if (myrrh) {
                _ally(
                  at,
                  r,
                  (me) => me.heal(math.max(1, (me.maxHp * .006).round())),
                );
              }
            },
          ),
        );
      case Skill.soulLantern:
        final exposed = _s1, glare = _cr;
        final r = _s2 ? s.range : s.range * .75;
        game.world.add(
          SkillZone(
            at: at,
            radius: r,
            life: _s2 ? 6 : 4,
            look: ZoneLook.light,
            tick: .5,
            onTick: (inside) {
              for (final e in inside) {
                if (exposed) _status(e, SkillStatus.mark, .7);
                if (glare) _status(e, SkillStatus.blind, .7);
              }
              _ally(
                at,
                r,
                (me) => me.heal(math.max(1, (me.maxHp * p).round())),
              );
            },
          ),
        );
      case Skill.overgrowth:
        final grasp = _s1, briar = _s2;
        game.world.add(
          SkillZone(
            at: at,
            radius: _cr ? s.range * 1.5 : s.range,
            life: 4,
            look: ZoneLook.thorns,
            tick: .5,
            onTick: (inside) {
              for (final e in inside) {
                _status(e, grasp ? SkillStatus.root : SkillStatus.chill, .7);
                if (briar) _hit(e, p, knock: 0);
              }
            },
          ),
        );
      case Skill.sanctuaryChime:
        fx
          ..ring(at, s.range, 0xFFFFF0A0, life: .8, width: 10)
          ..ring(at, s.range * .5, 0xFFFFFFFF, life: .5);
        Sfx.play('levelup');
        if (_me.isDead && echo && _me.position.distanceTo(at) <= s.range) {
          game.revive();
        }
        final shelter = _s1;
        _ally(at, s.range, (me) {
          me.cure(p);
          if (shelter) me.protect(p);
        });
        if (!echo && _cr) game.shockwave(s.range, .3);
      case Skill.lastRites:
        final e = _nearest(at, s.range);
        if (e == null) break;
        fx
          ..bolt(e.position - Vector2(0, 120), e.position, 0xFFFFF4C0)
          ..burst(e.position, 0xFFFFE890, count: 16);
        Sfx.play('hit');
        if (echo) break;
        if (_s1 && !e.isBoss && e.hp <= e.maxHp * (_cr ? 1 / 3 : .25)) {
          final spot = e.position.clone();
          game.strike(e, e.hp + 1, from: at, knock: 200, heavy: true);
          if (_s2) {
            game.world.add(
              Pickup(drop: const LootDrop(LootKind.heart, 15), at: spot),
            );
          }
        } else {
          _hit(e, p, knock: 220, heavy: true);
        }
      case Skill.choir:
        final hymn = _s2, bless = _cr;
        game.world.add(
          SaintLights(
            anchor0: _who,
            life: hymn ? 8 : 5,
            count: _s1 ? 3 : 1,
            onShoot: (from) {
              final e = _nearest(from, s.range);
              if (e == null) return;
              _shot(
                HeroShotKind.holy,
                from,
                (e.position - from).normalized() * 360,
                p,
                knock: 60,
              );
            },
            onPulse: (c) {
              if (!hymn) return;
              _ally(c, 60, (me) {
                me.heal(math.max(1, (me.maxHp * .01).round()));
                if (bless) me.cure(.5);
              });
            },
          ),
        );
    }
  }

  /// One Winter Snare trap.
  void _snare(
    Skill s,
    double p,
    Vector2 spot, {
    required bool freeze,
    required bool shatter,
  }) {
    final fx = game.fx;
    game.world.add(
      SkillZone(
        at: spot,
        radius: 20,
        life: 10,
        look: ZoneLook.trap,
        tick: .05,
        onTick: (inside) {},
        onUpdate: (z, _) {
          if (z.life > 9.7 || z.inside.isEmpty) return;
          z.life = 0;
          fx.explosion(z.position, s.range, 0xFFE8F8FF, 0xFF70B8F0);
          Sfx.play('boom', volume: .6);
          final hit = shatter ? _near(z.position, s.range) : z.inside.take(1);
          for (final e in hit.toList()) {
            _status(e, freeze ? SkillStatus.freeze : SkillStatus.chill, 2);
            _hit(e, p, knock: 0, trait: WeaponTrait.chill);
          }
        },
      ),
    );
  }

  /// A small explosion that hurts everything near [c].
  void _blast(Vector2 c, double r, double p, int color) {
    game.fx.explosion(c, r, 0xFFFFFFFF, color);
    Sfx.play('boom', volume: .5);
    for (final e in _near(c, r)) {
      _hit(e, p, knock: 200, heavy: true, from: c);
    }
  }

  /// One falling star of Starfall.
  void _star(Skill s, double p, Vector2 spot, double r, double delay) {
    final fx = game.fx;
    game.world.add(
      SkillZone(
        at: spot,
        radius: r,
        life: .5,
        look: ZoneLook.mark,
        delay: delay,
        onLand: (c) {
          fx
            ..bolt(c - Vector2(60, 220), c, 0xFFFFF0C0)
            ..explosion(c, r, 0xFFFFF8D0, 0xFFE0A040);
          game.shake(r < s.range ? 4 : 9);
          Sfx.play('boom');
          for (final e in _near(c, r)) {
            _hit(
              e,
              p,
              knock: 400,
              heavy: true,
              trait: WeaponTrait.burn,
              from: c,
            );
          }
        },
      ),
    );
  }

  // ---- class moves -------------------------------------------------------

  void _runMove(ClassMove m) {
    final fx = game.fx, at = _at, echo = _echo, tune = _tune;
    switch (m) {
      case ClassMove.tumble:
        final time = tune.time;
        if (!echo) _me.dash(time, 430);
        fx.burst(at, 0xFFB0A890, count: 8, speed: 70, size: 4);
        if (tune.strikes) {
          _later(
            time,
            () => _element(_who.position, tune.burstRadius, power: tune.power),
          );
        }
      case ClassMove.charge:
        final time = tune.time;
        if (!echo) {
          _me
            ..dash(time, 560)
            ..protect(time);
        }
        final struck = <Enemy>{};
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: time + .02,
            look: ZoneLook.none,
            tick: .03,
            followed: _who,
            onTick: (_) {
              fx.burst(_who.position, 0xFFB0A890, count: 2, speed: 40);
              if (!tune.strikes) return;
              for (final e in _near(_who.position, 24)) {
                if (!struck.add(e)) continue;
                _hit(e, tune.power, knock: 320, heavy: true);
                if (tune.stuns) _status(e, SkillStatus.freeze, .6);
                _element(e.position, 26);
              }
            },
          ),
        );
        Sfx.play('swing', volume: .6);
      case ClassMove.bulwark:
        if (!echo) {
          _me
            ..guardHalves = !tune.blocksAll
            ..guard(tune.time);
        }
        fx.ring(at, 30, 0xFFC8D0D8, life: .4, width: 4);
        Sfx.play('door', volume: .5);
        if (tune.bashes) _element(at, 60);
      case ClassMove.blink:
        final from = at, d = _aim * tune.distance;
        if (!echo) {
          if (tune.phases) {
            _me.phase(d);
          } else {
            _me.shift(d);
          }
          _me.protect(.15);
        }
        fx
          ..burst(from, 0xFFB8C8FF, count: 14, speed: 90)
          ..burst(from + d, 0xFFE8F0FF, count: 10, speed: 60);
        Sfx.play('dodge', volume: .5);
        if (tune.leavesBurst) _element(from, 55);
        if (tune.afterimage && !echo) {
          final decoy = MirrorDecoy(
            at: from,
            hp: (_me.maxHp * .2).round(),
            life: 1,
            sprite: game.spriteOf(_who),
            onCast: (_) {},
          );
          game.decoys.add(decoy);
          game.world.add(decoy);
        }
      case ClassMove.wispForm:
        final time = tune.time;
        if (!echo) {
          _me
            ..dash(time, 300)
            ..protect(time + .05);
        }
        fx.burst(at, 0xFFE8FFF0, count: 12, speed: 60, gravity: -60);
        _later(time, () {
          fx.burst(
            _who.position,
            0xFFB8F0A0,
            count: 14,
            speed: 80,
            gravity: -80,
          );
          final heal = tune.heal;
          if (heal > 0) {
            final r = tune.healsPartners ? 70.0 : 1.0;
            if (echo) {
              _ally(
                _who.position,
                r,
                (me) => me.heal(math.max(1, (me.maxHp * heal).round())),
              );
            } else {
              _me.heal(math.max(1, (_me.maxHp * heal).round()));
            }
            _element(_who.position, 50);
          }
          if (tune.purifies && !echo) _me.cure(.5);
        });
    }
  }

  /// The weapon's element, spent where a class move lands.
  void _element(Vector2 at, double r, {double power = 1}) {
    final fx = game.fx;
    switch (_trait) {
      case WeaponTrait.none:
        fx.ring(at, r, 0xFFD8D0C0, life: .3, width: 3);
        for (final e in _near(at, r)) {
          _hit(e, .3 * power, knock: 200, from: at);
        }
      case WeaponTrait.burn:
        game.world.add(
          SkillZone(at: at, radius: r * .8, life: .9, look: ZoneLook.fire),
        );
        for (final e in _near(at, r)) {
          _hit(e, .4 * power, knock: 80, trait: WeaponTrait.burn, from: at);
        }
      case WeaponTrait.chill:
        fx.burst(at, 0xFFB8E0FF, count: 14, speed: 110);
        for (final e in _near(at, r)) {
          _status(e, SkillStatus.chill, 2);
        }
      case WeaponTrait.leech:
        fx.burst(at, 0xFFD05060, count: 12, speed: 90);
        final n = math.min(3, _near(at, r).length);
        if (!_echo && n > 0) {
          _me.heal(math.max(1, (_me.maxHp * .02 * n).round()));
        }
      case WeaponTrait.chain:
        var n = 0;
        for (final e in _near(at, 150)) {
          if (n++ >= 2) break;
          fx.bolt(at, e.position, 0xFFE8E8A0);
          _hit(e, .6 * power, knock: 40, from: at);
        }
    }
  }
}
