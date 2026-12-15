import 'dart:math' as math;

/// Reusable movement/attack behaviours shared by all enemy types.
enum EnemyBehavior { chase, leap, kite, dash, explode }

/// Status effect applied to the player on hit.
enum HitEffect { none, poison, slow }

/// Look of an enemy projectile.
enum ShotKind { arrow, orb, venom, fire }

/// Stronger enemy variants with one twist each.
enum EliteKind {
  none('', 0xFFFFFFFF),

  /// Moves and attacks faster.
  frenzied('Frenzied', 0xFFE0453A),

  /// Takes less damage and cannot be staggered.
  stalwart('Stalwart', 0xFF6FA8DC),

  /// Explodes shortly after death.
  volatile('Volatile', 0xFFF0A030);

  const EliteKind(this.label, this.color);
  final String label;
  final int color;
}

/// Data-driven enemy definition. Pure Dart, no Flame imports.
class EnemyType {
  const EnemyType(
    this.id,
    this.name, {
    required this.behavior,
    required this.hp,
    required this.damage,
    required this.speed,
    required this.color,
    this.radius = 10,
    this.effect = HitEffect.none,
    this.xp = 10,
  });

  final String id;
  final String name;
  final EnemyBehavior behavior;
  final int hp;
  final int damage;
  final double speed;
  final int color; // ARGB
  final double radius;
  final HitEffect effect;
  final int xp;
}

const kEnemyTypes = <EnemyType>[
  EnemyType(
    'rat',
    'Giant Rat',
    behavior: EnemyBehavior.chase,
    hp: 24,
    damage: 8,
    speed: 105,
    color: 0xFF8A7A6A,
    radius: 8,
    xp: 8,
  ),
  EnemyType(
    'skeleton',
    'Skeleton',
    behavior: EnemyBehavior.chase,
    hp: 48,
    damage: 13,
    speed: 72,
    color: 0xFFD8D0BC,
    xp: 12,
  ),
  EnemyType(
    'spider',
    'Venom Spider',
    behavior: EnemyBehavior.leap,
    hp: 34,
    damage: 10,
    speed: 80,
    color: 0xFF4F6B3A,
    radius: 9,
    effect: HitEffect.poison,
    xp: 13,
  ),
  EnemyType(
    'archer',
    'Bone Archer',
    behavior: EnemyBehavior.kite,
    hp: 32,
    damage: 12,
    speed: 62,
    color: 0xFFB8A878,
    xp: 14,
  ),
  EnemyType(
    'cultist',
    'Cultist',
    behavior: EnemyBehavior.kite,
    hp: 40,
    damage: 10,
    speed: 55,
    color: 0xFF6A3A7A,
    effect: HitEffect.slow,
    xp: 16,
  ),
  EnemyType(
    'wolf',
    'Dire Wolf',
    behavior: EnemyBehavior.dash,
    hp: 52,
    damage: 15,
    speed: 92,
    color: 0xFF5A5F66,
    radius: 11,
    xp: 18,
  ),
  EnemyType(
    'boar',
    'Wild Boar',
    behavior: EnemyBehavior.dash,
    hp: 80,
    damage: 20,
    speed: 62,
    color: 0xFF7A4A2A,
    radius: 12,
    xp: 20,
  ),
  EnemyType(
    'bomber',
    'Cinder Imp',
    behavior: EnemyBehavior.explode,
    hp: 26,
    damage: 24,
    speed: 112,
    color: 0xFFD2601F,
    radius: 9,
    xp: 15,
  ),
];

/// Combat formulas, kept pure so they can be unit-tested.
class CombatMath {
  const CombatMath._();

  /// Damage after defence; always at least 1.
  static int damageAfterDefense(int attack, int defense) =>
      math.max(1, attack - (defense ~/ 2));

  /// Enemy damage grows more slowly than enemy health.
  static double damageDifficulty(double difficulty) =>
      1 + (difficulty - 1) * 0.6;

  /// Enemy stat scaled by room difficulty.
  static int scale(int base, double difficulty) =>
      math.max(1, (base * difficulty).round());

  /// Picks an enemy type for a spawn slot: deeper rooms unlock tougher types.
  static EnemyType pickType(int roomIndex, int slot, int roll) {
    final unlocked = math.min(kEnemyTypes.length, 3 + roomIndex ~/ 2);
    return kEnemyTypes[(roll + slot) % unlocked];
  }
}
