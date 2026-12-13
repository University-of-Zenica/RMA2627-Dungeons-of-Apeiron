import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../domain/cosmetics.dart';
import 'payment_gateway.dart';

final paymentGatewayProvider = Provider<PaymentGateway>(
  (_) => MockPaymentGateway(),
);

/// Applies shop results to the hero (gold, owned tints, selected tint).
class ShopActions {
  ShopActions(this.ref);
  final Ref ref;

  String get _uid => ref.read(authControllerProvider)?.uid ?? 'local';
  PlayerCharacter get _hero => ref.read(characterProvider)!;

  /// Buys a gold-priced tint. Returns an error message or null.
  String? buyTint(Cosmetic c) {
    final h = _hero;
    if (h.ownedTints.contains(c.id)) return 'Already owned.';
    if (h.gold < c.goldPrice) return 'Not enough gold.';
    ref
        .read(characterProvider.notifier)
        .update(
          h.copyWith(
            gold: h.gold - c.goldPrice,
            ownedTints: [...h.ownedTints, c.id],
            tint: c.id,
          ),
        );
    return null;
  }

  void selectTint(String id) =>
      ref.read(characterProvider.notifier).update(_hero.copyWith(tint: id));

  /// Pays by card; on success delivers the product.
  Future<PaymentRecord> purchase(Product p, CardDetails card) async {
    final rec = await ref.read(paymentGatewayProvider).charge(_uid, p, card);
    if (rec.status == PaymentStatus.succeeded) {
      final h = _hero;
      final tint = p.tintId;
      ref
          .read(characterProvider.notifier)
          .update(
            h.copyWith(
              gold: h.gold + p.gold,
              ownedTints: tint != null && !h.ownedTints.contains(tint)
                  ? [...h.ownedTints, tint]
                  : null,
            ),
          );
    }
    return rec;
  }

  /// Simulated refund: takes the purchased goods back.
  Future<void> refund(PaymentRecord rec) async {
    await ref.read(paymentGatewayProvider).refund(_uid, rec.id);
    final p = kProducts.firstWhere((x) => x.id == rec.productId);
    final h = _hero;
    final owned = [...h.ownedTints];
    var tint = h.tint;
    if (p.tintId != null) {
      owned.remove(p.tintId);
      if (tint == p.tintId) tint = 'crimson';
    }
    ref
        .read(characterProvider.notifier)
        .update(
          h.copyWith(
            gold: (h.gold - p.gold).clamp(0, 1 << 30),
            ownedTints: owned,
            tint: tint,
          ),
        );
  }
}

final shopActionsProvider = Provider<ShopActions>(ShopActions.new);
