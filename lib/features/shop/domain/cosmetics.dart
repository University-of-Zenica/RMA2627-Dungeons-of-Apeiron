import 'dart:ui';

/// Hero body-colour cosmetics. Gold tints cost dungeon gold; premium ones
/// are bought with the (mock) card payment.
class Cosmetic {
  const Cosmetic(this.id, this.name, this.color, {this.goldPrice = 0});
  final String id;
  final String name;
  final Color color;
  final int goldPrice;
}

const kCosmetics = [
  Cosmetic('crimson', 'Crimson', Color(0xFF8E2F2F)),
  Cosmetic('azure', 'Azure', Color(0xFF2F5E8E), goldPrice: 150),
  Cosmetic('forest', 'Forest', Color(0xFF3F7A3F), goldPrice: 150),
  Cosmetic('violet', 'Violet', Color(0xFF6E3F8E), goldPrice: 300),
  Cosmetic('ember', 'Ember', Color(0xFFC8622A), goldPrice: 300),
  // Premium (card purchase only).
  Cosmetic('royal', 'Royal Gold', Color(0xFFD4AF37)),
  Cosmetic('shadow', 'Shadow Black', Color(0xFF22222A)),
];

Cosmetic tintById(String id) =>
    kCosmetics.firstWhere((c) => c.id == id, orElse: () => kCosmetics.first);
