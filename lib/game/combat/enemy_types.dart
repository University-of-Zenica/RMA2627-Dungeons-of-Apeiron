import 'dart:math' as math;

/// Reusable movement/attack behaviours shared by all enemy types.
enum EnemyBehavior { chase, kite, dash, explode }

/// Status effect applied to the player on hit.
enum HitEffect { none, poison, slow }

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
    hp: 20,
    damage: 5,
    speed: 85,
    color: 0xFF8A7A6A,
    radius: 8,
    xp: 6,
  ),
  EnemyType(
    'skeleton',
    'Skeleton',
    behavior: EnemyBehavior.chase,
    hp: 35,
    damage: 8,
    speed: 65,
    color: 0xFFD8D0BC,
    xp: 10,
  ),
  EnemyType(
    'spider',
    'Venom Spider',
    behavior: EnemyBehavior.chase,
    hp: 28,
    damage: 5,
    speed: 75,
    color: 0xFF4F6B3A,
    radius: 9,
    effect: HitEffect.poison,
    xp: 12,
  ),
  EnemyType(
    'archer',
    'Bone Archer',
    behavior: EnemyBehavior.kite,
    hp: 25,
    damage: 7,
    speed: 55,
    color: 0xFFB8A878,
    xp: 12,
  ),
  EnemyType(
    'cultist',
    'Cultist',
    behavior: EnemyBehavior.kite,
    hp: 30,
    damage: 6,
    speed: 50,
    color: 0xFF6A3A7A,
    effect: HitEffect.slow,
    xp: 14,
  ),
  EnemyType(
    'wolf',
    'Dire Wolf',
    behavior: EnemyBehavior.dash,
    hp: 40,
    damage: 11,
    speed: 70,
    color: 0xFF5A5F66,
    radius: 11,
    xp: 16,
  ),
  EnemyType(
    'boar',
    'Wild Boar',
    behavior: EnemyBehavior.dash,
    hp: 55,
    damage: 14,
    speed: 60,
    color: 0xFF7A4A2A,
    radius: 12,
    xp: 18,
  ),
  EnemyType(
    'bomber',
    'Cinder Imp',
    behavior: EnemyBehavior.explode,
    hp: 18,
    damage: 20,
    speed: 95,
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

  /// Enemy stat scaled by room difficulty.
  static int scale(int base, double difficulty) =>
      math.max(1, (base * difficulty).round());

  /// Picks an enemy type for a spawn slot: deeper rooms unlock tougher types.
  static EnemyType pickType(int roomIndex, int slot, int roll) {
    final unlocked = math.min(kEnemyTypes.length, 3 + roomIndex ~/ 2);
    return kEnemyTypes[(roll + slot) % unlocked];
  }
}
