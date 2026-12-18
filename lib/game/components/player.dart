import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';

import '../../ui/gen_art.dart';
import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../art/sfx.dart';
import '../combat/attack_style.dart';
import '../combat/enemy_types.dart';
import '../combat/gear.dart';
import '../world/test_room.dart';
import 'floating_joystick.dart';

/// Anything enemies can hurt: the local [Player] or the co-op partner.
abstract interface class Damageable {
  Vector2 get position;
  bool get isDead;
  bool takeDamage(int raw, {HitEffect effect});
}

/// The local hero: moved by the joystick (or keyboard), attacks in short
/// combos, dodge-rolls through danger and suffers status effects.
class Player extends PositionComponent
    with HasGameReference<ApeironGame>
    implements Damageable {
  Player({
    required this.room,
    required this.joystick,
    required this.style,
    this.stats = const GearStats(),
    required Vector2 start,
    this.maxHp = 100,
    this.maxMp = 50,
    this.attackPower = 10,
    this.defense = 5,
    this.speed = 110,
  }) : hp = maxHp,
       mp = maxMp,
       super(
         position: start,
         size: Vector2.all(radius * 2),
         anchor: Anchor.center,
       );

  static const radius = 11.0;
  static const invulnerableTime = 0.5;
  static const mpRegenPerSecond = 3.0;
  static const dodgeCooldown = 1.0;
  static const _dodgeTime = 0.24;
  static const _dodgeSpeed = 430.0;
  static const _comboWindow = 0.45;
  static const _swingTime = 0.18;

  TestRoom room;
  final FloatingJoystick joystick;
  final AttackStyle style;
  final GearStats stats;
  int maxHp;
  int maxMp;
  int attackPower;
  int defense;
  final double speed;

  /// Keyboard movement (desktop/web playtesting).
  final Vector2 keys = Vector2.zero();

  /// Body colour (cosmetic tint bought in the shop).
  Color bodyColor = const Color(0xFF8E2F2F);

  /// Sprite set (e.g. `knight_m`); null = draw the plain disc.
  String? spriteBase;

  int hp;
  int mp;
  double _t = 0;
  double _shield = 0;
  double _abilityCooldown = 0;
  double _abilityCooldownMax = 1;
  double _cooldown = 0;
  double _sinceAttack = 9;
  int _combo = 0;
  double _invulnerable = 0;
  double _swing = 0;
  ComboStep? _swingStep;
  double _spin = 0;
  double _dodge = 0;
  double _dodgeCooldown = 0;
  double _poison = 0;
  double _poisonTick = 0;
  double _slow = 0;
  double _mpFrac = 0;
  bool _moving = false;
  bool _facingLeft = false;

  /// Unit vector the hero attacks towards.
  final Vector2 aim = Vector2(1, 0);
  final Vector2 moveDir = Vector2(1, 0);

  /// Where the held weapon points: the aim while attacking, otherwise the
  /// way the hero walks.
  final Vector2 look = Vector2(1, 0);
  final Vector2 _impulse = Vector2.zero();
  final _trail = <Offset>[];

  /// Called when HP reaches 0.
  void Function()? onDeath;

  /// Asked before dying; returns the health to come back with, if any.
  int? Function()? cheatDeath;

  // Temporary effects of utility items.
  double _haste = 1, _hasteTime = 0;
  double _fury = 1, _furyTime = 0;
  double _immune = 0;
  int _barrier = 0;
  double _barrierTime = 0;

  double get fury => _furyTime > 0 ? _fury : 1;
  double get haste => _hasteTime > 0 ? _haste : 1;
  int get barrier => _barrierTime > 0 ? _barrier : 0;

  void hasten(double factor, double seconds) {
    _haste = factor;
    _hasteTime = seconds;
  }

  void enrage(double factor, double seconds) {
    _fury = factor;
    _furyTime = seconds;
  }

  void cure(double immunity) {
    _poison = _slow = 0;
    _immune = immunity;
  }

  void harden(int amount, double seconds) {
    _barrier = amount;
    _barrierTime = seconds;
  }

  /// Dragged along [d] (total distance) by a boss.
  void pull(Vector2 d) {
    if (steadfast) return;
    if (_dodge <= 0 && _shield <= 0) _impulse.setFrom(d * 10);
  }

  // Skill tree effects, set by the game.
  /// Defence root key: no drag, slows last half as long.
  bool steadfast = false;

  /// Bulwark throws shots back (Special root 5).
  bool guardReflects = false;

  /// Bulwark only halves damage (Special root 0).
  bool guardHalves = false;

  /// Each hit in an unbroken combo is 5% faster (Machete crown).
  bool frenzy = false;

  /// Shots left that are loosed 30% faster (Quickdraw).
  int quickShots = 0;

  /// Throws back enemy shots now.
  bool get reflectsShots => _shield > 0 || (_guard > 0 && guardReflects);

  @override
  bool get isDead => hp <= 0;
  bool get isPoisoned => _poison > 0;
  bool get isSlowed => _slow > 0;
  bool get shielded => _shield > 0 || _guard > 0;
  bool get isDodging => _dodge > 0;
  bool get isGuarding => _guard > 0;

  // Skill states (seconds left).
  double _guard = 0, _parry = 0, _tough = 0, _heavyFeet = 0;
  double _walkFactor = 1;
  double _dodgeSpeedNow = _dodgeSpeed;

  /// Blocks everything for [seconds] (Bulwark); hits are reported to the
  /// game so it can throw attackers back.
  void guard(double seconds) => _guard = seconds;

  /// Riposte: the next hit within [seconds] is turned into a counter.
  void parry(double seconds) => _parry = seconds;

  /// Takes half damage for [seconds].
  void toughen(double seconds) => _tough = seconds;

  /// Walks at [factor] of normal speed for [seconds] (0 = stands still).
  void plant(double seconds, double factor) {
    _heavyFeet = seconds;
    _walkFactor = factor;
  }

  /// Untouchable for [seconds].
  void protect(double seconds) =>
      _invulnerable = math.max(_invulnerable, seconds);

  /// The class move is ready again at once.
  void readyMove() => _dodgeCooldown = 0;

  /// Phase Step: to the free spot nearest [d] away, through anything inside
  /// the room; walks as far as walls allow if there is none.
  void phase(Vector2 d) {
    final to = room.phaseSpot(Offset(x, y), Offset(d.x, d.y), radius);
    if (to == null) {
      shift(d);
      return;
    }
    position.setValues(to.dx, to.dy);
  }

  /// The ability button is ready again at once.
  void readySkill() => _abilityCooldown = 0;

  /// Puts the class move on [seconds] of cooldown.
  void moveUsed(double seconds) {
    _dodgeCooldown = seconds;
    _moveCooldownMax = seconds;
  }

  double _moveCooldownMax = dodgeCooldown;
  bool get moveReady => !isDead && _dodge <= 0 && _dodgeCooldown <= 0;

  /// A dash along the movement direction: [speed] for [seconds].
  void dash(double seconds, double speed) {
    _dodge = seconds;
    _dodgeSpeedNow = speed;
    _impulse.setZero();
  }

  /// Moves at once by [d], stopped by walls.
  void shift(Vector2 d) {
    const steps = 6;
    for (var i = 0; i < steps; i++) {
      _move(d / steps.toDouble());
    }
  }

  double get abilityCooldownLeft => _abilityCooldown;
  double get abilityCooldownFraction =>
      (_abilityCooldown / _abilityCooldownMax).clamp(0, 1);
  double get dodgeCooldownFraction =>
      (_dodgeCooldown / _moveCooldownMax).clamp(0, 1);
  int get comboIndex => _combo;
  bool get canAttack => !isDead && _cooldown <= 0 && _dodge <= 0;

  /// Applies enemy damage (reduced by defence). Returns true if it landed.
  @override
  bool takeDamage(int raw, {HitEffect effect = HitEffect.none}) {
    if (isDead || _invulnerable > 0 || _dodge > 0) return false;
    if (_parry > 0) {
      _parry = 0;
      if (isMounted) game.onParry();
      return false;
    }
    var halved = false;
    if (_shield > 0 || _guard > 0) {
      if (_guard > 0 && isMounted) game.onGuardBlock();
      if (_shield > 0 || !guardHalves) return false;
      halved = true;
    }
    if (isMounted && game.godMode) return false;
    var dmg = math.max(
      1,
      (CombatMath.damageAfterDefense(raw, defense) * (1 - stats.reduction))
          .round(),
    );
    if (barrier > 0) {
      final soaked = math.min(_barrier, dmg);
      _barrier -= soaked;
      dmg -= soaked;
    }
    if (_tough > 0) dmg = math.max(1, dmg ~/ 2);
    if (halved) dmg = math.max(1, dmg ~/ 2);
    _invulnerable = invulnerableTime;
    if (isMounted) {
      game.fx
        ..text(position, '$dmg', 0xFFFF5040, size: 13)
        ..burst(position, 0xFFB02020, count: 8);
      game.shake(4);
      if (game.useArt && game.hudLayout.vibration) {
        HapticFeedback.lightImpact().ignore();
      }
    }
    Sfx.play('hurt', volume: 0.5);
    if (_immune <= 0) {
      if (effect == HitEffect.poison) _poison = 3;
      if (effect == HitEffect.slow) _slow = steadfast ? .8 : 1.6;
    }
    _hurt(dmg);
    if (isMounted && !isDead) game.onHeroHurt();
    return true;
  }

  /// Starts the ability cooldown and spends [cost] MP; false if not possible.
  bool spendMp(int cost, double cooldown) {
    if (isDead || mp < cost || _abilityCooldown > 0) return false;
    mp -= cost;
    _abilityCooldown = _abilityCooldownMax = cooldown;
    return true;
  }

  /// Spends [amount] health on a skill; never kills.
  void pay(int amount) {
    if (isDead) return;
    hp = math.max(1, hp - amount);
    if (isMounted) game.fx.text(position, '-$amount', 0xFFD02030, size: 12);
  }

  void restoreMp(int amount) => mp = (mp + amount).clamp(0, maxMp);

  /// Blocks all damage and reflects projectiles for [seconds].
  void shield(double seconds) => _shield = seconds;

  /// Whirlwind animation: the weapon spins around the hero.
  void spin(double seconds) => _spin = seconds;

  void heal(int amount, {bool quiet = false}) {
    if (isDead) return;
    final before = hp;
    hp = (hp + amount).clamp(0, maxHp);
    if (!quiet && isMounted && hp > before) {
      game.fx.text(position, '+${hp - before}', 0xFF7CE07C, size: 12);
    }
  }

  /// Co-op: rises again with [health] HP and a moment of safety.
  void revive(int health) {
    if (!isDead) return;
    hp = health.clamp(1, maxHp);
    _poison = 0;
    _invulnerable = 2;
  }

  void _hurt(int amount) {
    if (isDead) return;
    if (isMounted && game.godMode) return;
    hp = (hp - amount).clamp(0, maxHp);
    if (hp > 0) return;
    final back = cheatDeath?.call();
    if (back != null) {
      hp = back;
      _invulnerable = 2;
      return;
    }
    onDeath?.call();
  }

  /// Starts the next combo step, or returns null while on cooldown.
  ComboStep? beginAttack() {
    if (!canAttack) return null;
    if (_sinceAttack > _comboWindow) _combo = 0;
    final step = style.combo[_combo];
    _combo = (_combo + 1) % style.combo.length;
    var quick = 1 + stats.attackSpeed + (haste > 1 ? 0.2 : 0);
    if (frenzy) quick += .05 * _combo;
    if (quickShots > 0) {
      quickShots--;
      quick += .3;
    }
    _cooldown = step.cooldown / quick;
    _sinceAttack = 0;
    _swing = _swingTime;
    _swingStep = step;
    _facingLeft = aim.x < 0;
    if (step.lunge > 0) _impulse.setFrom(aim * step.lunge);
    return step;
  }

  /// Rolls in the movement direction, untouchable while rolling.
  bool dodge() {
    if (isDead || _dodge > 0 || _dodgeCooldown > 0) return false;
    _dodge = _dodgeTime;
    _dodgeSpeedNow = _dodgeSpeed;
    moveUsed(dodgeCooldown * (1 - stats.dodge));
    _impulse.setZero();
    return true;
  }

  Vector2 get _input {
    if (game.inScene) return Vector2.zero();
    if (keys.length2 > 0) return keys.normalized();
    return joystick.delta.isZero() ? Vector2.zero() : joystick.relativeDelta;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (isDead) return;
    _cooldown = math.max(0, _cooldown - dt);
    if (_cooldown == 0) _sinceAttack += dt;
    _abilityCooldown = math.max(0, _abilityCooldown - dt);
    _dodgeCooldown = math.max(0, _dodgeCooldown - dt);
    _shield = math.max(0, _shield - dt);
    _guard = math.max(0, _guard - dt);
    _parry = math.max(0, _parry - dt);
    _tough = math.max(0, _tough - dt);
    _heavyFeet = math.max(0, _heavyFeet - dt);
    _swing = math.max(0, _swing - dt);
    _spin = math.max(0, _spin - dt);
    _invulnerable = math.max(0, _invulnerable - dt);
    _slow = math.max(0, _slow - dt);
    _hasteTime = math.max(0, _hasteTime - dt);
    _furyTime = math.max(0, _furyTime - dt);
    _immune = math.max(0, _immune - dt);
    _barrierTime = math.max(0, _barrierTime - dt);
    if (mp < maxMp) {
      _mpFrac += mpRegenPerSecond * (1 + stats.mpRegen) * dt;
      final whole = _mpFrac.floor();
      if (whole > 0) {
        _mpFrac -= whole;
        restoreMp(whole);
      }
    }
    if (_poison > 0) {
      _poison -= dt;
      _poisonTick += dt;
      if (_poisonTick >= 1) {
        _poisonTick = 0;
        final tick = math.max(3, maxHp ~/ 45);
        game.fx.text(position, '$tick', 0xFF9AD04A);
        _hurt(tick);
      }
    }

    final input = _input;
    _moving = input.length2 > 0.01;
    if (_moving) {
      moveDir.setFrom(input.normalized());
      if (_swing <= 0 && input.x.abs() > 0.1) _facingLeft = input.x < 0;
    }
    if (_swing > 0 || _sinceAttack < 0.35) {
      look.setFrom(aim);
    } else if (_moving) {
      // Turn smoothly towards the walking direction.
      look.lerp(moveDir, math.min(1, dt * 14));
      if (look.length2 < 1e-4) look.setFrom(moveDir);
      look.normalize();
    }
    if (_dodge > 0) {
      _dodge -= dt;
      _trail.add(Offset(position.x, position.y));
      if (_trail.length > 6) _trail.removeAt(0);
      _move(moveDir * (_dodgeSpeedNow * dt));
    } else {
      if (_trail.isNotEmpty) _trail.removeAt(0);
      final pace =
          speed *
          haste *
          (isSlowed ? 0.55 : 1) *
          (_swing > 0 ? 0.55 : 1) *
          (_heavyFeet > 0 ? _walkFactor : 1) *
          (_guard > 0 ? 0.3 : 1);
      _move(input * (pace * dt) + _impulse * dt);
      _impulse.scale(math.max(0, 1 - 10 * dt));
    }
    priority = position.y.round();
  }

  void _move(Vector2 d) {
    if (d.length2 == 0) return;
    final p = room.move(
      Offset(position.x, position.y),
      Offset(d.x, d.y),
      radius,
    );
    position.setValues(p.dx, p.dy);
  }

  static final _paint = Paint();
  static final _ring = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    const c = Offset(radius, radius);
    final frames = spriteBase == null || !GameArt.ready
        ? null
        : GameArt.character(spriteBase!, moving: _moving && !isDead);
    if (frames == null) {
      canvas.drawCircle(c, radius, _paint..color = bodyColor);
      return;
    }
    const feet = Offset(radius, radius * 2 + 2);
    for (final (i, p) in _trail.indexed) {
      GameArt.drawAnim(
        canvas,
        frames,
        _t,
        feet + Offset(p.dx - position.x, p.dy - position.y),
        GameArt.heroScale,
        flip: _facingLeft,
        tint: const Color(0xFF9FC4E8),
        alpha: 25 + i * 18,
      );
    }
    GameArt.shadow(canvas, feet, radius);
    if (isDead) {
      canvas.save();
      canvas.translate(feet.dx, feet.dy);
      canvas.rotate(math.pi / 2);
      GameArt.drawAnim(
        canvas,
        frames,
        0,
        const Offset(0, 8),
        GameArt.heroScale,
        tint: const Color(0x66000000),
      );
      canvas.restore();
      return;
    }
    final tint = isPoisoned
        ? const Color(0x886E8E2F)
        : isSlowed
        ? const Color(0x883F5E8E)
        : (bodyColor.toARGB32() == 0xFF8E2F2F ? null : bodyColor.withAlpha(60));
    final weaponBehind = (_swing > 0 ? aim.y : look.y) < -0.3;
    if (weaponBehind) _drawWeapon(canvas, c);
    GameArt.drawAnim(
      canvas,
      frames,
      _t,
      feet,
      GameArt.heroScale,
      flip: _facingLeft,
      tint: tint,
      alpha: _invulnerable > 0 && (_invulnerable * 16).floor().isEven
          ? 110
          : 255,
      fps: _moving ? 12 : 6,
    );
    if (!weaponBehind) _drawWeapon(canvas, c);
    if (barrier > 0) {
      _ring
        ..color = const Color(0xC0C8BCA0)
        ..strokeWidth = 3;
      canvas.drawCircle(c - const Offset(0, 4), 21, _ring);
    }
    if (_furyTime > 0 || _hasteTime > 0) {
      _ring
        ..color = Color(_furyTime > 0 ? 0xA0F07030 : 0xA0F0E070)
        ..strokeWidth = 2;
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: 34, height: 13),
        _ring,
      );
    }
    if (_shield > 0) _drawShield(canvas, c);
    if (_guard > 0) _drawGuard(canvas, c);
    if (_parry > 0) {
      _ring
        ..color = const Color(0xE0FFFFFF)
        ..strokeWidth = 2;
      canvas.drawArc(
        Rect.fromCircle(center: c - const Offset(0, 4), radius: 18),
        math.atan2(aim.y, aim.x) - .8,
        1.6,
        false,
        _ring,
      );
    }
  }

  /// Bulwark: a tower shield planted towards the aim.
  void _drawGuard(Canvas canvas, Offset c) {
    final at = c + Offset(aim.x, aim.y) * 14 - const Offset(0, 4);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(math.atan2(aim.y, aim.x));
    _paint.color = const Color(0xFF1A1410);
    canvas.drawRect(const Rect.fromLTWH(-4, -13, 8, 26), _paint);
    _paint.color = const Color(0xFF8A9098);
    canvas.drawRect(const Rect.fromLTWH(-2, -11, 5, 22), _paint);
    _paint.color = const Color(0xFFC8D0D8);
    canvas.drawRect(const Rect.fromLTWH(-2, -11, 2, 22), _paint);
    canvas.restore();
  }

  Sprite? _madeSprite;

  void _drawWeapon(Canvas canvas, Offset c) {
    if (_dodge > 0 || (isMounted && game.fists)) return;
    final made = GenArt.image('weapons/${style.id}');
    final sprite = made != null
        ? (_madeSprite ??= Sprite(made))
        : GameArt.still(style.weapon);
    if (sprite == null) return;
    final side = _facingLeft ? -1.0 : 1.0;
    final aimAngle = math.atan2(aim.y, aim.x);
    if (style.shot == HeroShotKind.arrow) {
      // The bow points where the hero looks, and at the target when firing.
      GameArt.drawWeapon(
        canvas,
        sprite,
        c + Offset(look.x, look.y) * 11,
        math.atan2(look.y, look.x),
        centred: true,
        recolor: style.recolor,
      );
      return;
    }
    var hand = c + Offset(side * 8, 6);
    var angle = side * 0.45; // resting, blade up
    if (_spin > 0) {
      angle = _t * 26;
      hand = c;
    } else if (_swing > 0) {
      final f = 1 - _swing / _swingTime, step = _swingStep!;
      hand = c + Offset(aim.x, aim.y) * 8 + const Offset(0, 3);
      angle = style.shot != null
          ? aimAngle + math.pi / 2 - side * 0.5 * (1 - f)
          : aimAngle +
                math.pi / 2 +
                (_combo.isEven ? 1 : -1) *
                    math.min(step.halfArc, 2.2) *
                    (2 * f - 1);
    }
    GameArt.drawWeapon(
      canvas,
      sprite,
      hand,
      angle,
      recolor: style.recolor,
      // Resting in the left hand, the blade is mirrored too.
      flip: _facingLeft && _swing <= 0 && _spin <= 0,
    );
  }

  void _drawShield(Canvas canvas, Offset c) {
    final r = 27.0 * (1 + 0.05 * math.sin(_t * 9));
    final centre = c - const Offset(0, 4);
    final fading = _shield < 0.6 && (_shield * 14).floor().isEven;
    canvas.drawCircle(
      centre,
      r,
      _paint..color = Color(fading ? 0x18A0C8F0 : 0x3880B0E8),
    );
    _ring
      ..color = const Color(0xDDB8DCFF)
      ..strokeWidth = 2.5;
    canvas.drawCircle(centre, r, _ring);
    // Rotating rune plates.
    _ring.strokeWidth = 5;
    for (var i = 0; i < 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: r),
        _t * 2.2 + i * math.pi / 2,
        0.5,
        false,
        _ring,
      );
    }
  }
}
