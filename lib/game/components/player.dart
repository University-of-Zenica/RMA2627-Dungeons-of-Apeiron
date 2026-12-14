import 'dart:ui';

import 'package:flame/components.dart';

import '../combat/enemy_types.dart';
import '../world/test_room.dart';

/// Anything enemies can hurt: the local [Player] or the co-op partner.
abstract interface class Damageable {
  Vector2 get position;
  bool get isDead;
  bool takeDamage(int raw, {HitEffect effect});
}

/// Hero: a coloured disc moved by the joystick, blocked by walls. Has HP,
/// a melee/ranged swing, brief invulnerability after a hit and status effects.
class Player extends PositionComponent implements Damageable {
  Player({
    required this.room,
    required this.joystick,
    required Vector2 start,
    this.maxHp = 100,
    this.maxMp = 50,
    this.attackPower = 10,
    this.defense = 5,
    this.speed = 110,
    this.attackRange = 52,
  }) : hp = maxHp,
       mp = maxMp,
       super(
         position: start,
         size: Vector2.all(radius * 2),
         anchor: Anchor.center,
       );

  static const radius = 11.0;
  static const attackCooldown = 0.45;
  static const invulnerableTime = 0.5;

  TestRoom room;
  final JoystickComponent joystick;
  int maxHp;
  int maxMp;
  int attackPower;
  int defense;
  final double speed;
  final double attackRange;

  /// Body colour (cosmetic tint bought in the shop).
  Color bodyColor = const Color(0xFF8E2F2F);

  int hp;
  int mp;
  double _shield = 0;
  double _abilityCooldown = 0;
  double _cooldown = 0;
  double _invulnerable = 0;
  double _swingFlash = 0;
  double _poison = 0;
  double _poisonTick = 0;
  double _slow = 0;

  /// Called when HP reaches 0.
  void Function()? onDeath;

  @override
  bool get isDead => hp <= 0;
  bool get isPoisoned => _poison > 0;
  bool get isSlowed => _slow > 0;
  bool get shielded => _shield > 0;
  double get abilityCooldownLeft => _abilityCooldown;
  static const mpRegenPerSecond = 3.0;
  double _mpFrac = 0;
  bool get canAttack => !isDead && _cooldown <= 0;

  /// Applies enemy damage (reduced by defence). Returns true if it landed.
  @override
  bool takeDamage(int raw, {HitEffect effect = HitEffect.none}) {
    if (isDead || _invulnerable > 0 || _shield > 0) return false;
    _hurt(CombatMath.damageAfterDefense(raw, defense));
    _invulnerable = invulnerableTime;
    if (effect == HitEffect.poison) _poison = 3;
    if (effect == HitEffect.slow) _slow = 2;
    return true;
  }

  /// Starts the ability cooldown and spends [cost] MP; false if not possible.
  bool spendMp(int cost, double cooldown) {
    if (isDead || mp < cost || _abilityCooldown > 0) return false;
    mp -= cost;
    _abilityCooldown = cooldown;
    return true;
  }

  void restoreMp(int amount) => mp = (mp + amount).clamp(0, maxMp);

  /// Blocks all damage for [seconds] (Shield Wall).
  void shield(double seconds) => _shield = seconds;

  void heal(int amount) => hp = (hp + amount).clamp(0, maxHp);

  void _hurt(int amount) {
    if (isDead) return;
    hp = (hp - amount).clamp(0, maxHp);
    if (hp == 0) onDeath?.call();
  }

  /// Swings at every enemy within [attackRange]. [targets] are damaged via
  /// [hitEnemy]; returns how many were hit.
  int attack(
    Iterable<PositionComponent> targets,
    void Function(PositionComponent) hitEnemy,
  ) {
    if (!canAttack) return 0;
    _cooldown = attackCooldown;
    _swingFlash = 0.12;
    var n = 0;
    for (final t in targets.toList()) {
      if (t.position.distanceTo(position) <= attackRange) {
        hitEnemy(t);
        n++;
      }
    }
    return n;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isDead) return;
    if (_cooldown > 0) _cooldown -= dt;
    if (_abilityCooldown > 0) _abilityCooldown -= dt;
    if (_shield > 0) _shield -= dt;
    if (mp < maxMp) {
      _mpFrac += mpRegenPerSecond * dt;
      final whole = _mpFrac.floor();
      if (whole > 0) {
        _mpFrac -= whole;
        restoreMp(whole);
      }
    }
    if (_invulnerable > 0) _invulnerable -= dt;
    if (_swingFlash > 0) _swingFlash -= dt;
    if (_slow > 0) _slow -= dt;
    if (_poison > 0) {
      _poison -= dt;
      _poisonTick += dt;
      if (_poisonTick >= 1) {
        _poisonTick = 0;
        _hurt(2);
      }
    }
    if (joystick.direction == JoystickDirection.idle) return;
    final d = joystick.relativeDelta * speed * (isSlowed ? 0.5 : 1) * dt;
    final p = room.move(
      Offset(position.x, position.y),
      Offset(d.x, d.y),
      radius,
    );
    position.setValues(p.dx, p.dy);
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    if (_swingFlash > 0) {
      canvas.drawCircle(
        c,
        attackRange,
        Paint()
          ..color = const Color(0x55E0C070)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    if (_shield > 0) {
      canvas.drawCircle(
        c,
        radius + 5,
        Paint()
          ..color = const Color(0xAA7AA8D8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    final blink = _invulnerable > 0 && (_invulnerable * 20).floor().isEven;
    var color = isPoisoned ? const Color(0xFF6E8E2F) : bodyColor;
    if (isSlowed) color = const Color(0xFF3F5E8E);
    canvas.drawCircle(
      c,
      radius,
      Paint()..color = blink ? color.withAlpha(110) : color,
    );
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..color = const Color(0x8A000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}
