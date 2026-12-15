import '../generation/seeded_random.dart';

enum UtilityEffect {
  heal,
  mana,
  haste,
  fury,
  cure,
  barrier,
  smoke,
  fire,
  frost,
  revive,
}

/// A consumable carried during a run: bought for gold or found as loot.
class UtilityItem {
  const UtilityItem(
    this.id,
    this.name,
    this.effect, {
    required this.description,
    required this.price,
    required this.icon,
    this.recolor,
    this.amount = 0,
    this.seconds = 0,
    this.stack = 3,
    this.rarity = 10,
  });

  final String id;
  final String name;
  final UtilityEffect effect;
  final String description;

  /// Gold price in the first room.
  final int price;

  /// Sprite name and optional tint (ARGB, alpha = strength).
  final String icon;
  final int? recolor;

  final double amount;
  final double seconds;

  /// How many fit into one bag slot.
  final int stack;

  /// Weight when looted or stocked by the merchant.
  final int rarity;

  /// Prices follow the gold dropped deeper down.
  int priceAt(int roomIndex) => (price * (1 + 0.06 * roomIndex)).round();
}

const kUtilityItems = <UtilityItem>[
  UtilityItem(
    'heal',
    'Healing Draught',
    UtilityEffect.heal,
    description: 'Restores 30% of your health.',
    price: 25,
    icon: 'flask_red',
    amount: .3,
    rarity: 26,
  ),
  UtilityItem(
    'heal2',
    'Greater Healing Draught',
    UtilityEffect.heal,
    description: 'Restores 65% of your health.',
    price: 60,
    icon: 'flask_big_red',
    amount: .65,
  ),
  UtilityItem(
    'mana',
    'Mana Phial',
    UtilityEffect.mana,
    description: 'Restores 70% of your mana.',
    price: 22,
    icon: 'flask_blue',
    amount: .7,
    rarity: 16,
  ),
  UtilityItem(
    'haste',
    'Quicksilver Tonic',
    UtilityEffect.haste,
    description: 'Move 35% and attack 20% faster for 12 s.',
    price: 35,
    icon: 'flask_yellow',
    amount: .35,
    seconds: 12,
  ),
  UtilityItem(
    'fury',
    'Berserker Brew',
    UtilityEffect.fury,
    description: 'Deal 40% more damage for 12 s.',
    price: 42,
    icon: 'flask_big_yellow',
    amount: .4,
    seconds: 12,
  ),
  UtilityItem(
    'antidote',
    'Antidote',
    UtilityEffect.cure,
    description: 'Cures poison and slowness, immune to both for 20 s.',
    price: 18,
    icon: 'flask_green',
    seconds: 20,
  ),
  UtilityItem(
    'stone',
    'Stoneskin Elixir',
    UtilityEffect.barrier,
    description: 'Absorbs damage worth 40% of your health for 15 s.',
    price: 45,
    icon: 'flask_big_green',
    amount: .4,
    seconds: 15,
  ),
  UtilityItem(
    'smoke',
    'Smoke Bomb',
    UtilityEffect.smoke,
    description: 'Enemies lose sight of you for 3 s.',
    price: 38,
    icon: 'bomb',
    recolor: 0xB0B0B8C8,
    seconds: 3,
  ),
  UtilityItem(
    'fire',
    'Fire Flask',
    UtilityEffect.fire,
    description: 'Blasts everything around you for 350% damage.',
    price: 35,
    icon: 'bomb',
    recolor: 0x90F07030,
    amount: 3.5,
  ),
  UtilityItem(
    'frost',
    'Frost Salts',
    UtilityEffect.frost,
    description: 'Stuns ordinary enemies for 3 s and slows bosses.',
    price: 48,
    icon: 'flask_big_blue',
    seconds: 3,
    rarity: 7,
  ),
  UtilityItem(
    'phoenix',
    'Phoenix Heart',
    UtilityEffect.revive,
    description: 'Works by itself: revives you once with half your health.',
    price: 220,
    icon: 'ui_heart_full',
    recolor: 0x90F0A030,
    amount: .5,
    stack: 1,
    rarity: 1,
  ),
];

final _byId = {for (final i in kUtilityItems) i.id: i};

UtilityItem? utilityById(String id) => _byId[id];

/// Weighted random item.
UtilityItem rollUtility(SeededRandom r) {
  var n = r.nextInt(kUtilityItems.fold(0, (a, i) => a + i.rarity));
  for (final i in kUtilityItems) {
    if ((n -= i.rarity) < 0) return i;
  }
  return kUtilityItems.first;
}

/// What the merchant behind boss room [index] sells: always healing and mana,
/// plus four others.
List<UtilityItem> merchantStock(int seed, int index) {
  final r = SeededRandom.derived(seed, [index, 3737]);
  final stock = {_byId['heal']!, _byId['heal2']!, _byId['mana']!};
  while (stock.length < 7) {
    stock.add(rollUtility(r));
  }
  return stock.toList();
}

/// The in-run bag: six kinds of utility items, a few of each.
class Bag {
  Bag([Map<String, int> start = const {}]) {
    for (final e in start.entries) {
      if (utilityById(e.key) != null && e.value > 0) items[e.key] = e.value;
    }
  }

  static const slots = 6;
  final items = <String, int>{};

  int countOf(String id) => items[id] ?? 0;

  bool canAdd(UtilityItem i) =>
      items.containsKey(i.id) ? items[i.id]! < i.stack : items.length < slots;

  bool add(UtilityItem i) {
    if (!canAdd(i)) return false;
    items[i.id] = countOf(i.id) + 1;
    return true;
  }

  bool take(String id) {
    final n = countOf(id);
    if (n == 0) return false;
    if (n == 1) {
      items.remove(id);
    } else {
      items[id] = n - 1;
    }
    return true;
  }
}
