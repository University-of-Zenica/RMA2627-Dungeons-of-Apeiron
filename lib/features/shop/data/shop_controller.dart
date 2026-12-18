import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/art/sfx.dart';
import '../../../game/combat/gear.dart';
import '../../../ui/skin.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../domain/cosmetics.dart';
import 'payment_gateway.dart';

final paymentGatewayProvider = Provider<PaymentGateway>(
  (_) => MockPaymentGateway(),
);

/// Purchases and changes for the selected hero: gear, colours, Aperon.
class ShopActions {
  ShopActions(this.ref);
  final Ref ref;

  String get _uid => ref.read(authControllerProvider)?.uid ?? 'local';
  PlayerCharacter get _hero => ref.read(characterProvider)!;
  void _save(PlayerCharacter h) => ref.read(rosterProvider.notifier).update(h);

  /// Coins on success, a dull thud on refusal.
  String? _ring(String? error, {String ok = 'buy'}) {
    Sfx.play(error == null ? ok : 'denied', volume: .6);
    return error;
  }

  /// Buys a tint. Returns an error message or null.
  String? buyTint(Cosmetic c) => _ring(_buyTint(c));

  String? _buyTint(Cosmetic c) {
    final h = _hero;
    if (h.ownedTints.contains(c.id)) return 'Already owned.';
    if (h.aperon < c.price) return 'Not enough Aperon.';
    _save(
      h.copyWith(
        aperon: h.aperon - c.price,
        ownedTints: [...h.ownedTints, c.id],
        tint: c.id,
      ),
    );
    return null;
  }

  void selectTint(String id) {
    Sfx.play('equip', volume: .6);
    _save(_hero.copyWith(tint: id));
  }

  /// Buys an interface skin for the whole account (paid with the selected
  /// hero's Aperon) and puts it on. Returns an error message or null.
  String? buySkin(UiSkin skin) => _ring(_buySkin(skin));

  String? _buySkin(UiSkin skin) {
    final h = _hero;
    final owned = ref.read(rosterProvider).ownedSkins;
    if (owned.contains(skin.id) || skin.price == 0) return 'Already owned.';
    if (h.aperon < skin.price) return 'Not enough Aperon.';
    _save(h.copyWith(aperon: h.aperon - skin.price));
    ref
        .read(rosterProvider.notifier)
        .setSkins(skin: skin.id, owned: [...owned, skin.id]);
    return null;
  }

  void selectSkin(String id) {
    Sfx.play('equip', volume: .6);
    ref.read(rosterProvider.notifier).setSkins(skin: id);
  }

  /// Buys [item] and puts it on (unless a paused run keeps the old gear).
  /// Returns an error message or null.
  String? buyGear(GearItem item) => _ring(_buyGear(item));

  String? _buyGear(GearItem item) {
    final h = _hero;
    if (!item.fits(h.characterClass)) {
      return 'Only for the ${item.owner!.displayName}.';
    }
    if (h.owns(item)) return 'Already owned.';
    if (h.bestRoom < item.reachRoom) {
      return 'Reach room ${item.reachRoom} once to unlock this.';
    }
    if (h.aperon < item.price) return 'Not enough Aperon.';
    _save(
      h.copyWith(aperon: h.aperon - item.price, gear: [...h.gear, item.id]),
    );
    if (h.run == null) _wear(item);
    return null;
  }

  /// Puts on an owned [item]. Gear is fixed for a whole run, so it cannot be
  /// swapped while one is paused.
  String? wear(GearItem item) => _ring(_wear(item), ok: 'equip');

  String? _wear(GearItem item) {
    final h = _hero;
    if (!h.owns(item) || !item.fits(h.characterClass)) return 'Not owned.';
    if (h.run != null) return 'Finish or abandon the paused run first.';
    _save(h.copyWith(worn: [..._othersThan(item.slot), item.id]));
    return null;
  }

  String? takeOff(GearSlot slot) {
    if (_hero.run != null) return 'Finish or abandon the paused run first.';
    _save(_hero.copyWith(worn: _othersThan(slot)));
    return null;
  }

  List<String> _othersThan(GearSlot slot) => [
    for (final id in _hero.worn)
      if (gearById(id)?.slot != slot) id,
  ];

  /// Pays by card; on success delivers the product to the selected hero.
  Future<PaymentRecord> purchase(Product p, CardDetails card) async {
    final id = _hero.id;
    final rec = await ref
        .read(paymentGatewayProvider)
        .charge(_uid, p, card, heroId: id);
    final h = _byId(id);
    if (rec.status == PaymentStatus.succeeded && h != null) {
      final tint = p.tintId;
      _save(
        h.copyWith(
          aperon: h.aperon + p.aperon,
          ownedTints: tint != null && !h.ownedTints.contains(tint)
              ? [...h.ownedTints, tint]
              : null,
        ),
      );
    }
    return rec;
  }

  PlayerCharacter? _byId(String? id) {
    for (final h in ref.read(rosterProvider).heroes) {
      if (h.id == id) return h;
    }
    return null;
  }

  /// Simulated refund: takes the goods back from the hero that got them.
  /// Returns an error message or null.
  Future<String?> refund(PaymentRecord rec) async {
    final p = productById(rec.productId);
    final h = _byId(rec.heroId);
    if (h != null && h.aperon < p.aperon) {
      return '${h.name} has already spent this Aperon.';
    }
    await ref.read(paymentGatewayProvider).refund(_uid, rec.id);
    if (h == null) return null;
    _save(
      h.copyWith(
        aperon: h.aperon - p.aperon,
        ownedTints: [
          for (final t in h.ownedTints)
            if (t != p.tintId) t,
        ],
        tint: h.tint == p.tintId ? 'crimson' : null,
      ),
    );
    return null;
  }
}

final shopActionsProvider = Provider<ShopActions>(ShopActions.new);

/// The account's interface skin; dungeon stone without a hero.
final uiSkinProvider = Provider<UiSkin>(
  (ref) => skinById(ref.watch(characterProvider)?.uiSkin),
);

/// Menu skins the account owns (shared by all heroes).
final ownedSkinsProvider = Provider<List<String>>(
  (ref) => ref.watch(rosterProvider).ownedSkins,
);
