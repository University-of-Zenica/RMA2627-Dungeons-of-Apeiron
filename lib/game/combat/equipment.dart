import '../generation/seeded_random.dart';

enum EquipSlot { weapon, armor, trinket }

/// A piece of gear. Bonuses are added to the hero's stats while equipped.
class EquipmentItem {
  const EquipmentItem(
    this.id,
    this.name,
    this.slot, {
    this.attack = 0,
    this.defense = 0,
    this.maxHp = 0,
    this.maxMp = 0,
  });

  final String id;
  final String name;
  final EquipSlot slot;
  final int attack;
  final int defense;
  final int maxHp;
  final int maxMp;

  String get summary => [
    if (attack != 0) '+$attack ATK',
    if (defense != 0) '+$defense DEF',
    if (maxHp != 0) '+$maxHp HP',
    if (maxMp != 0) '+$maxMp MP',
  ].join('  ');
}

/// All gear in the dungeon, ordered roughly weakest to strongest per slot.
const kEquipment = <EquipmentItem>[
  EquipmentItem('rusty_sword', 'Rusty Sword', EquipSlot.weapon, attack: 3),
  EquipmentItem('iron_blade', 'Iron Blade', EquipSlot.weapon, attack: 6),
  EquipmentItem(
    'knights_sword',
    "Knight's Sword",
    EquipSlot.weapon,
    attack: 10,
  ),
  EquipmentItem('runed_axe', 'Runed Axe', EquipSlot.weapon, attack: 15),
  EquipmentItem('leather_vest', 'Leather Vest', EquipSlot.armor, defense: 3),
  EquipmentItem(
    'chain_mail',
    'Chain Mail',
    EquipSlot.armor,
    defense: 6,
    maxHp: 10,
  ),
  EquipmentItem(
    'plate_armor',
    'Plate Armor',
    EquipSlot.armor,
    defense: 10,
    maxHp: 20,
  ),
  EquipmentItem(
    'dragon_scale',
    'Dragon Scale',
    EquipSlot.armor,
    defense: 14,
    maxHp: 35,
  ),
  EquipmentItem('bone_charm', 'Bone Charm', EquipSlot.trinket, maxMp: 15),
  EquipmentItem(
    'silver_ring',
    'Silver Ring',
    EquipSlot.trinket,
    attack: 2,
    maxMp: 10,
  ),
  EquipmentItem(
    'wardens_sigil',
    "Warden's Sigil",
    EquipSlot.trinket,
    defense: 3,
    maxHp: 15,
    maxMp: 20,
  ),
  EquipmentItem(
    'lich_phylactery',
    'Lich Phylactery',
    EquipSlot.trinket,
    attack: 5,
    maxMp: 40,
  ),
];

/// Seeded gear drops. Deeper rooms favour stronger items.
class GearTable {
  const GearTable._();

  /// ~8% of normal kills drop gear; bosses always do.
  static int? roll(SeededRandom r, {required bool boss, required int room}) {
    if (!boss && r.nextInt(100) >= 8) return null;
    // Tier 0..3 grows with depth (boss drops are one tier better).
    final tier = ((room ~/ 5) + (boss ? 1 : 0)).clamp(0, 3);
    final slot = r.nextInt(3);
    final low = tier == 0 ? 0 : tier - 1;
    final pickTier = low + r.nextInt(tier - low + 1);
    final base = slot * 4;
    // Trinkets only have 4 tiers as well, so the same indexing works.
    return base + pickTier;
  }
}

/// Bag of found gear plus one equipped item per slot.
class Inventory {
  final List<int> bag = []; // indices into [kEquipment]
  final Map<EquipSlot, int> equipped = {};

  void add(int itemIndex) => bag.add(itemIndex);

  EquipmentItem? equippedIn(EquipSlot slot) {
    final i = equipped[slot];
    return i == null ? null : kEquipment[i];
  }

  /// Totals of all equipped bonuses.
  ({int attack, int defense, int maxHp, int maxMp}) get bonus {
    var a = 0, d = 0, h = 0, m = 0;
    for (final i in equipped.values) {
      final it = kEquipment[i];
      a += it.attack;
      d += it.defense;
      h += it.maxHp;
      m += it.maxMp;
    }
    return (attack: a, defense: d, maxHp: h, maxMp: m);
  }

  /// Equips bag item [itemIndex]; any item in that slot goes back to the bag.
  void equip(int itemIndex) {
    if (!bag.remove(itemIndex)) return;
    final slot = kEquipment[itemIndex].slot;
    final old = equipped[slot];
    if (old != null) bag.add(old);
    equipped[slot] = itemIndex;
  }

  void unequip(EquipSlot slot) {
    final old = equipped.remove(slot);
    if (old != null) bag.add(old);
  }
}
