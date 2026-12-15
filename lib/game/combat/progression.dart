import '../generation/seeded_random.dart';
import 'utility_items.dart';

/// XP / level rules. Pure Dart so they can be unit-tested. Levels last for one
/// run; only Aperon and gear are kept.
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

  /// Deeper monsters are worth more.
  static int xpAt(int base, int roomIndex) =>
      (base * (1 + 0.04 * roomIndex)).round();
}

enum LootKind { heart, gold, blessing, item }

class LootDrop {
  const LootDrop(this.kind, this.amount) : item = null;
  const LootDrop.item(UtilityItem this.item) : kind = LootKind.item, amount = 1;

  final LootKind kind;

  /// Health percentage, gold or attack.
  final int amount;
  final UtilityItem? item;
}

/// Seeded loot: 10% heart, 38% gold, 5% utility item, otherwise nothing.
class LootTable {
  const LootTable._();

  static LootDrop? roll(SeededRandom r, {int room = 0}) {
    final v = r.nextInt(100);
    if (v < 10) return const LootDrop(LootKind.heart, 12);
    if (v < 48) return LootDrop(LootKind.gold, 3 + r.nextInt(6) + room ~/ 3);
    if (v < 53) return LootDrop.item(rollUtility(r));
    return null;
  }

  static int bossGold(int room) => 50 + room * 4;
}
