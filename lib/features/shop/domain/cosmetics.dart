import 'dart:ui';

/// Hero body-colour cosmetics. Most cost Aperon; premium ones
/// are bought with the (mock) card payment.
class Cosmetic {
  const Cosmetic(this.id, this.name, this.color, {this.price = 0});
  final String id;
  final String name;
  final Color color;
  final int price;
}

const kCosmetics = [
  Cosmetic('crimson', 'Crimson', Color(0xFF8E2F2F)),
  Cosmetic('azure', 'Azure', Color(0xFF2F5E8E), price: 25),
  Cosmetic('forest', 'Forest', Color(0xFF3F7A3F), price: 25),
  Cosmetic('violet', 'Violet', Color(0xFF6E3F8E), price: 60),
  Cosmetic('ember', 'Ember', Color(0xFFC8622A), price: 60),
  // Premium (card purchase only).
  Cosmetic('royal', 'Royal Gold', Color(0xFFD4AF37)),
  Cosmetic('shadow', 'Shadow Black', Color(0xFF22222A)),
];

Cosmetic tintById(String id) =>
    kCosmetics.firstWhere((c) => c.id == id, orElse: () => kCosmetics.first);
