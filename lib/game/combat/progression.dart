import '../generation/seeded_random.dart';
import 'enemy_types.dart';

/// XP / level rules. Pure Dart so they can be unit-tested.
class Progression {
  const Progression._();

  /// Total XP needed to reach [level] (level 1 needs 0).
  static int xpForLevel(int level) =>
      level <= 1 ? 0 : 40 * (level - 1) * level ~/ 2;

  static int levelForXp(int xp) {
    var level = 1;
    while (xp >= xpForLevel(level + 1)) {
      level++;
    }
    return level;
  }

  static const hpPerLevel = 10;
  static const attackPerLevel = 2;
  static const mpPerLevel = 5;
}

/// [item] drops carry an index into `kEquipment` in [LootDrop.amount].
enum LootKind { potion, gold, blessing, item }

class LootDrop {
  const LootDrop(this.kind, this.amount);
  final LootKind kind;
  final int amount;
}

/// Seeded loot table: ~25% potion, ~35% gold, otherwise nothing.
class LootTable {
  const LootTable._();

  static LootDrop? roll(SeededRandom r, {required bool boss, int room = 0}) {
    if (boss) return LootDrop(LootKind.gold, 50 + room * 5);
    final v = r.nextInt(100);
    if (v < 25) return const LootDrop(LootKind.potion, 20);
    if (v < 60) return LootDrop(LootKind.gold, 3 + r.nextInt(6) + room ~/ 2);
    return null;
  }
}

/// Four bosses, cycled every fifth room. Each combines a dash pattern with a
/// radial projectile burst.
const kBossTypes = <EnemyType>[
  EnemyType(
    'boss_warden',
    'Crypt Warden',
    behavior: EnemyBehavior.dash,
    hp: 260,
    damage: 14,
    speed: 55,
    color: 0xFF9A9A8A,
    radius: 20,
    xp: 80,
  ),
  EnemyType(
    'boss_widow',
    'Brood Widow',
    behavior: EnemyBehavior.dash,
    hp: 320,
    damage: 15,
    speed: 60,
    color: 0xFF3E5B2E,
    radius: 21,
    effect: HitEffect.poison,
    xp: 110,
  ),
  EnemyType(
    'boss_lich',
    'Hollow Lich',
    behavior: EnemyBehavior.dash,
    hp: 380,
    damage: 17,
    speed: 60,
    color: 0xFF5A3A8A,
    radius: 20,
    effect: HitEffect.slow,
    xp: 140,
  ),
  EnemyType(
    'boss_drake',
    'Ember Drake',
    behavior: EnemyBehavior.dash,
    hp: 460,
    damage: 20,
    speed: 65,
    color: 0xFFB8461C,
    radius: 22,
    xp: 180,
  ),
];

EnemyType bossForRoom(int roomIndex) =>
    kBossTypes[((roomIndex + 1) ~/ 5 - 1).clamp(0, 1 << 20) %
        kBossTypes.length];
