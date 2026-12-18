import 'dart:math' as math;

import 'package:flame/components.dart';

import 'apeiron_game.dart';
import 'art/sfx.dart';
import 'combat/attack_style.dart';
import 'combat/progression.dart';
import 'combat/skills.dart';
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
  }) {
    _who = who;
    _aim = dir.length2 > 0 ? dir.normalized() : Vector2(1, 0);
    _echo = echo;
    _trait = trait;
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
          game.startWhirlwind(p);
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
          _hit(e, p, knock: 160, trait: WeaponTrait.burn);
        }
        if (!echo) game.reapUntil = game.clock + 3;
      case Skill.hurlAxe:
        if (!echo) game.fists = true;
        _shot(
          HeroShotKind.axe,
          at + _aim * 12,
          _aim * 380,
          p,
          life: s.range / 380 * 2,
          pierce: 99,
          knock: 140,
          returnTo: _who,
          onEnd: echo ? null : (_) => game.fists = false,
        );
        Sfx.play('swing');
      case Skill.gnash:
        if (!echo) _me.plant(2, .35);
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: 2,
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
                  _hit(e, p, knock: 30, trait: WeaponTrait.burn);
                }
              }
              Sfx.play('hit', volume: .3);
            },
          ),
        );
      case Skill.riposte:
        if (!echo) {
          _me.parry(.6);
          game.riposte = p;
        }
        fx.ring(at, 26, 0xFFFFFFFF, life: .3, width: 3);
      case Skill.bloodPact:
        if (!echo) {
          _me.pay((_me.hp * .2).round());
          _me.enrage(p, 6);
          game.pactUntil = game.clock + 6;
        }
        fx
          ..ring(at, 60, 0xFFD02030, life: .6, width: 8)
          ..burst(at, 0xFFB01020, count: 24, speed: 140, gravity: 80);
        Sfx.play('ability');
      case Skill.solarVerdict:
        final to = _spot(200, 80);
        if (!echo) game.leap(to, .4);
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
                  trait: WeaponTrait.burn,
                  from: c,
                );
                if (e.position.distanceTo(c) < 50) {
                  _status(e, SkillStatus.blind, 2.5);
                }
              }
            },
          ),
        );

      // Tank.
      case Skill.shieldWall:
        if (!echo) {
          _me.shield(p);
          game.shockwave(s.range, .8);
        }
        fx.ring(at, s.range, 0xFFB8DCFF, width: 9);
        game.shake(4);
      case Skill.toll:
        fx
          ..ring(at, s.range, 0xFFFFE070, width: 8)
          ..ring(at, s.range * .6, 0xFFFFF4C0, life: .5);
        Sfx.play('door');
        game.shake(4);
        if (!echo) _me.toughen(4);
        for (final e in _near(at, s.range)) {
          _hit(e, p, knock: 200);
          _status(e, SkillStatus.freeze, .5);
          _status(e, SkillStatus.taunt, 4);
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
        for (final e in _cone(s.range, 1.1)) {
          _hit(e, p, knock: 0, trait: WeaponTrait.burn);
          _status(e, SkillStatus.root, 1.5);
          fx.burst(e.position, 0xFF6A5040, count: 8, speed: 60);
        }
      case Skill.dropAnvil:
        final to = _spot(220, 90);
        game.world.add(
          SkillZone(
            at: to,
            radius: s.range,
            life: 5,
            look: ZoneLook.anvil,
            delay: 1,
            onLand: (c) {
              fx
                ..burst(c, 0xFF9A8A78, count: 26, speed: 220, size: 5)
                ..ring(c, s.range, 0xFFE8D8A8, width: 8);
              game.shake(8);
              Sfx.play('boom');
              for (final e in _near(c, s.range)) {
                _hit(e, p, knock: 380, heavy: true, from: c);
              }
            },
            onUpdate: (z, _) => blockShots(game, z, 22),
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
          _hit(e, boss ? p * .6 : p, knock: 260, heavy: true);
          _me.heal((_me.maxHp * (boss ? .04 : (e.isDead ? .1 : .05))).round());
        }
      case Skill.moonswing:
        if (!echo) {
          _me
            ..plant(3, .5)
            ..spin(3);
        }
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: 3,
            look: ZoneLook.none,
            tick: .25,
            followed: _who,
            onUpdate: (z, dt) {
              if (echo || game.isGuest) return;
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
        game.world.add(
          SkillZone(
            at: at + _aim * 20,
            to: at + _aim * s.range,
            radius: 16,
            life: 4,
            look: ZoneLook.crack,
            onLand: (_) {},
            onTick: (inside) {
              for (final e in inside) {
                _hit(e, p * .12, knock: 0, trait: WeaponTrait.chill);
              }
            },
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
          _hit(e, p, knock: 0, heavy: true, trait: WeaponTrait.chill);
          _status(e, SkillStatus.freeze, 1);
          fx.burst(e.position, 0xFFB8E0FF, count: 10, speed: 120, gravity: 200);
        }

      // Archer.
      case Skill.multishot:
        final count = 4 + skillRank(_level);
        for (var i = 0; i < count; i++) {
          final d = angle + (i - (count - 1) / 2) * 0.14;
          _shot(
            HeroShotKind.arrow,
            at + _aim * 12,
            Vector2(math.cos(d), math.sin(d)) * 450,
            p,
            knock: 180,
            heavy: true,
            pierce: 1,
          );
        }
        game.shake(2);
      case Skill.pinningShot:
        _shot(
          HeroShotKind.arrow,
          at + _aim * 12,
          _aim * 620,
          p,
          heavy: true,
          knock: 60,
          onHit: (e) {
            _status(e, SkillStatus.root, 2);
            fx.burst(e.position, 0xFFE8D8B0, count: 8, speed: 80);
          },
        );
        Sfx.play('swing');
      case Skill.deadeye:
        if (!echo) _me.plant(.6, 0);
        fx.ring(at + _aim * 14, 12, 0xFFFFF0C0, life: .6, width: 2);
        _later(.6, () {
          _shot(
            HeroShotKind.arrow,
            _who.position + _aim * 14,
            _aim * 900,
            p,
            life: s.range / 900,
            heavy: true,
            pierce: 99,
            knock: 250,
          );
          fx.burst(_who.position + _aim * 16, 0xFFFFF0C0, count: 10);
          Sfx.play('swing');
          game.shake(3);
        });
      case Skill.arrowRain:
        game.world.add(
          SkillZone(
            at: _spot(260, 140),
            radius: s.range,
            life: 2,
            look: ZoneLook.rain,
            tick: .2,
            delay: .25,
            onTick: (inside) {
              for (final e in inside) {
                _hit(e, p, knock: 20);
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
          blast: s.range,
          heavy: true,
          knock: 300,
          trait: WeaponTrait.burn,
          onEnd: (c) => game.world.add(
            SkillZone(
              at: c,
              radius: 60,
              life: 3,
              look: ZoneLook.fire,
              tick: .4,
              onTick: (inside) {
                for (final e in inside) {
                  _hit(e, p * .12, knock: 0, trait: WeaponTrait.burn);
                }
              },
            ),
          ),
        );
      case Skill.winterSnare:
        game.world.add(
          SkillZone(
            at: _spot(160, 60),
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
              for (final e in _near(z.position, s.range)) {
                _status(e, SkillStatus.freeze, 2);
                _hit(e, p, knock: 0, trait: WeaponTrait.chill);
              }
            },
          ),
        );
      case Skill.thunderhead:
        game.world.add(
          StormCloud(
            anchor0: _who,
            life: 5,
            onStrike: (from) {
              final list = _near(_who.position, s.range).toList();
              if (list.isEmpty) return;
              final e = list[(game.clock * 10).floor() % list.length];
              fx.bolt(from, e.position, 0xFFFFF4A0);
              Sfx.play('hit', volume: .4);
              _hit(e, p, knock: 40, trait: WeaponTrait.chain);
            },
          ),
        );

      // Mage.
      case Skill.fireball:
        _shot(
          HeroShotKind.fireball,
          at + _aim * 16,
          _aim * 270,
          p,
          knock: 320,
          heavy: true,
          blast: s.range,
        );
      case Skill.wispSwarm:
        for (var i = 0; i < 5; i++) {
          final d = angle + (i - 2) * .5;
          _shot(
            HeroShotKind.wisp,
            at + _aim * 10,
            Vector2(math.cos(d), math.sin(d)) * 170,
            p,
            life: 3,
            knock: 40,
            homing: 5,
          );
        }
      case Skill.wallOfFlame:
        final c = at + _aim * s.range;
        final side = Vector2(-_aim.y, _aim.x) * 85;
        game.world.add(
          SkillZone(
            at: c - side,
            to: c + side,
            radius: 13,
            life: 4,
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
        if (!echo) game.prisonPower = p;
        _status(e, SkillStatus.imprison, 3);
      case Skill.mirrorSelf:
        final decoy = MirrorDecoy(
          at: at + Vector2(-_aim.y, _aim.x) * 26,
          hp: (_me.maxHp * .4).round(),
          life: 5,
          sprite: game.spriteOf(_who),
          onCast: (from) {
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
      case Skill.ballLightning:
        _shot(
          HeroShotKind.orb,
          at + _aim * 16,
          _aim * 70,
          p,
          life: 4,
          pierce: 99,
          knock: 20,
          zapEvery: .3,
          onZap: (c) {
            var n = 0;
            for (final e in _near(c, s.range)) {
              if (n++ >= 2) break;
              fx.bolt(c, e.position, 0xFFD8E4FF);
              _hit(e, p, knock: 30, trait: WeaponTrait.chain);
            }
          },
        );
      case Skill.starfall:
        game.world.add(
          SkillZone(
            at: _spot(260, 140),
            radius: s.range,
            life: .5,
            look: ZoneLook.mark,
            delay: 1.2,
            onLand: (c) {
              fx
                ..bolt(c - Vector2(60, 220), c, 0xFFFFF0C0)
                ..explosion(c, s.range, 0xFFFFF8D0, 0xFFE0A040);
              game.shake(9);
              Sfx.play('boom');
              for (final e in _near(c, s.range)) {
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

      // Healer.
      case Skill.healingAura:
        if (!echo) {
          _me.heal((_me.maxHp * p).round());
          game.shockwave(s.range, 1.5);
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
        game.world.add(
          SkillZone(
            at: at,
            radius: s.range,
            life: 5,
            look: ZoneLook.incense,
            tick: .3,
            onTick: (inside) {
              for (final e in inside) {
                _status(e, SkillStatus.chill, .6);
                _status(e, SkillStatus.confuse, .6);
              }
            },
          ),
        );
      case Skill.soulLantern:
        game.world.add(
          SkillZone(
            at: at,
            radius: s.range,
            life: 6,
            look: ZoneLook.light,
            tick: .5,
            onTick: (inside) {
              for (final e in inside) {
                _status(e, SkillStatus.mark, .7);
              }
              _ally(
                at,
                s.range,
                (me) => me.heal(math.max(1, (me.maxHp * p).round())),
              );
            },
          ),
        );
      case Skill.overgrowth:
        game.world.add(
          SkillZone(
            at: at,
            radius: s.range,
            life: 4,
            look: ZoneLook.thorns,
            tick: .5,
            onTick: (inside) {
              for (final e in inside) {
                _status(e, SkillStatus.root, .7);
                _hit(e, p, knock: 0);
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
        _ally(at, s.range, (me) {
          me
            ..cure(p)
            ..protect(p);
        });
      case Skill.lastRites:
        final e = _nearest(at, s.range);
        if (e == null) break;
        fx
          ..bolt(e.position - Vector2(0, 120), e.position, 0xFFFFF4C0)
          ..burst(e.position, 0xFFFFE890, count: 16);
        Sfx.play('hit');
        if (echo) break;
        if (!e.isBoss && e.hp <= e.maxHp * .25) {
          final spot = e.position.clone();
          game.strike(e, e.hp + 1, from: at, knock: 200, heavy: true);
          game.world.add(
            Pickup(drop: const LootDrop(LootKind.heart, 15), at: spot),
          );
        } else {
          _hit(e, p, knock: 220, heavy: true);
        }
      case Skill.choir:
        game.world.add(
          SaintLights(
            anchor0: _who,
            life: 8,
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
            onPulse: (c) => _ally(
              c,
              60,
              (me) => me.heal(math.max(1, (me.maxHp * .01).round())),
            ),
          ),
        );
    }
  }

  // ---- class moves -------------------------------------------------------

  void _runMove(ClassMove m) {
    final fx = game.fx, at = _at, echo = _echo;
    switch (m) {
      case ClassMove.tumble:
        if (!echo) _me.dash(.24, 430);
        fx.burst(at, 0xFFB0A890, count: 8, speed: 70, size: 4);
        _later(.24, () => _element(_who.position, 50));
      case ClassMove.charge:
        if (!echo) {
          _me
            ..dash(.3, 560)
            ..protect(.3);
        }
        final struck = <Enemy>{};
        game.world.add(
          SkillZone(
            at: at,
            radius: 0,
            life: .32,
            look: ZoneLook.none,
            tick: .03,
            followed: _who,
            onTick: (_) {
              fx.burst(_who.position, 0xFFB0A890, count: 2, speed: 40);
              for (final e in _near(_who.position, 24)) {
                if (!struck.add(e)) continue;
                _hit(e, .8, knock: 320, heavy: true);
                _status(e, SkillStatus.freeze, .5);
                _element(e.position, 26);
              }
            },
          ),
        );
        Sfx.play('swing', volume: .6);
      case ClassMove.bulwark:
        if (!echo) _me.guard(1);
        fx.ring(at, 30, 0xFFC8D0D8, life: .4, width: 4);
        Sfx.play('door', volume: .5);
        _element(at, 60);
      case ClassMove.blink:
        final from = at;
        if (!echo) {
          _me
            ..shift(_aim * 95)
            ..protect(.15);
        }
        fx
          ..burst(from, 0xFFB8C8FF, count: 14, speed: 90)
          ..burst(from + _aim * 95, 0xFFE8F0FF, count: 10, speed: 60);
        Sfx.play('dodge', volume: .5);
        _element(from, 55);
      case ClassMove.wispForm:
        if (!echo) {
          _me
            ..dash(.6, 300)
            ..protect(.65);
        }
        fx.burst(at, 0xFFE8FFF0, count: 12, speed: 60, gravity: -60);
        _later(.6, () {
          fx.burst(
            _who.position,
            0xFFB8F0A0,
            count: 14,
            speed: 80,
            gravity: -80,
          );
          if (!echo) _me.heal(math.max(1, (_me.maxHp * .04).round()));
          _element(_who.position, 50);
        });
    }
  }

  /// The weapon's element, spent where a class move lands.
  void _element(Vector2 at, double r) {
    final fx = game.fx;
    switch (_trait) {
      case WeaponTrait.none:
        fx.ring(at, r, 0xFFD8D0C0, life: .3, width: 3);
        for (final e in _near(at, r)) {
          _hit(e, .3, knock: 200, from: at);
        }
      case WeaponTrait.burn:
        game.world.add(
          SkillZone(at: at, radius: r * .8, life: .9, look: ZoneLook.fire),
        );
        for (final e in _near(at, r)) {
          _hit(e, .4, knock: 80, trait: WeaponTrait.burn, from: at);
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
          _hit(e, .6, knock: 40, from: at);
        }
    }
  }
}
