/// What a shop item does when bought.
enum ShopEffect { heal, maxHp, attack, defense }

class ShopItem {
  const ShopItem(
    this.name,
    this.description,
    this.price,
    this.effect,
    this.amount,
  );
  final String name;
  final String description;
  final int price;
  final ShopEffect effect;
  final int amount;
}

/// In-run merchant stock (spent with dungeon gold). Pure data.
const kShopItems = <ShopItem>[
  ShopItem('Healing Draught', 'Restore 50 HP', 20, ShopEffect.heal, 50),
  ShopItem('Hearty Stew', '+15 max HP', 45, ShopEffect.maxHp, 15),
  ShopItem('Whetstone', '+3 attack', 60, ShopEffect.attack, 3),
  ShopItem('Iron Plate', '+4 defence', 60, ShopEffect.defense, 4),
];
