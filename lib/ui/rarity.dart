import 'dart:ui';

/// How rare an item is; colours its slot glow and tag.
enum Rarity {
  common('Common', Color(0xFFBDB5A6)),
  uncommon('Uncommon', Color(0xFF6CCB4A)),
  rare('Rare', Color(0xFF4A9BF0)),
  epic('Epic', Color(0xFFB45CF0)),
  legendary('Legendary', Color(0xFFFF9A2A));

  const Rarity(this.label, this.color);
  final String label;
  final Color color;

  /// Gear and skins: by their Aperon price.
  static Rarity ofAperon(int price) => switch (price) {
    0 => common,
    < 60 => uncommon,
    < 150 => rare,
    < 300 => epic,
    _ => legendary,
  };

  /// Utility items: by their loot weight (lower = rarer).
  static Rarity ofWeight(int weight) => switch (weight) {
    >= 20 => common,
    >= 10 => uncommon,
    >= 6 => rare,
    >= 3 => epic,
    _ => legendary,
  };
}
