import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/features/shop/data/payment_gateway.dart';
import 'package:dungeons_of_apeiron/features/shop/data/shop_controller.dart';
import 'package:dungeons_of_apeiron/features/social/data/social_repository.dart';
import 'package:dungeons_of_apeiron/game/combat/gear.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final gw = MockPaymentGateway(clock: () => DateTime(2026, 12, 11));
  const exp = '12/30';

  test('Visa and Mastercard succeed; history records them', () async {
    final a = await gw.charge(
      'u',
      kProducts[0],
      const CardDetails('4242 4242 4242 4242', exp, '123'),
    );
    final b = await gw.charge(
      'u',
      kProducts[1],
      const CardDetails('5555555555554444', exp, '123'),
    );
    expect(a.status, PaymentStatus.succeeded);
    expect(a.brand, 'Visa');
    expect(b.brand, 'Mastercard');
    expect((await gw.history('u')).length, 2);
  });

  test('declines are recorded as failed', () async {
    final r = await gw.charge(
      'd',
      kProducts[0],
      const CardDetails('4000000000000002', exp, '123'),
    );
    expect(r.status, PaymentStatus.failed);
    final f = await gw.charge(
      'd',
      kProducts[0],
      const CardDetails('4000000000009995', exp, '123'),
    );
    expect(f.failureReason, 'Insufficient funds.');
  });

  test('invalid input throws', () async {
    for (final c in [
      const CardDetails('4242424242424241', exp, '123'),
      const CardDetails('4242424242424242', '01/20', '123'),
      const CardDetails('4242424242424242', exp, '12'),
      const CardDetails('3782 8224 6310 005', exp, '123'),
    ]) {
      expect(
        () => gw.charge('x', kProducts[0], c),
        throwsA(isA<PaymentException>()),
      );
    }
  });

  test('refund only for succeeded payments', () async {
    final r = await gw.charge(
      'r',
      kProducts[0],
      const CardDetails('4242424242424242', exp, '123'),
    );
    expect((await gw.refund('r', r.id)).status, PaymentStatus.refunded);
    expect(() => gw.refund('r', r.id), throwsA(isA<PaymentException>()));
  });

  test('leaderboard sorts and filters', () async {
    final repo = LocalLeaderboardRepository();
    await repo.submit(
      'me',
      const PlayerCharacter(
        name: 'Me',
        characterClass: CharacterClass.mage,
        country: 'Croatia',
        level: 8,
        bestRoom: 12,
      ),
    );
    final all = await repo.top();
    expect(all.first.name, 'Sample Knight');
    expect(all[1].name, 'Me');
    final hr = await repo.top(country: 'Croatia');
    expect(hr.map((e) => e.name), ['Me', 'Sample Mage']);
  });

  test('Aperon and gear belong to one hero only', () async {
    final box = ProviderContainer();
    addTearDown(box.dispose);
    final roster = box.read(rosterProvider.notifier);
    final shop = box.read(shopActionsProvider);
    PlayerCharacter hero() => box.read(characterProvider)!;
    PlayerCharacter make(String name) => PlayerCharacter(
      name: name,
      characterClass: CharacterClass.warrior,
      country: 'X',
    );
    roster.create(make('A'));
    final a = hero().id;
    final rec = await shop.purchase(
      kProducts.firstWhere((p) => p.aperon == 400),
      const CardDetails('4242424242424242', exp, '123'),
    );
    expect(hero().aperon, 400);

    final armor = kArmors
        .where((g) => g.owner == CharacterClass.warrior && g.reachRoom > 0)
        .first;
    expect(shop.buyGear(armor), contains('Reach room'));
    roster.update(hero().copyWith(bestRoom: armor.reachRoom));
    expect(shop.buyGear(armor), isNull);
    expect(hero().aperon, 400 - armor.price);
    expect(hero().loadout.inSlot(GearSlot.armor)?.id, armor.id);
    expect(await shop.refund(rec), contains('already spent'));

    roster.create(make('B'));
    expect(hero().name, 'B');
    expect(hero().aperon, 0);
    expect(hero().owns(armor), isFalse);
    expect(shop.wear(armor), isNotNull);

    roster.select(a);
    expect(hero().name, 'A');
    roster.update(
      hero().copyWith(
        run: const RunSave(
          seed: 1,
          room: 9,
          xp: 0,
          gold: 0,
          hp: 1,
          mp: 1,
          kills: 0,
        ),
      ),
    );
    expect(shop.takeOff(GearSlot.armor), contains('paused run'));
    roster.delete(a);
    expect(hero().name, 'B');
  });

  test('hero map round-trips new fields', () {
    const h = PlayerCharacter(
      name: 'A',
      characterClass: CharacterClass.tank,
      country: 'X',
      bestRoom: 7,
      tint: 'royal',
      ownedTints: ['crimson', 'royal'],
      guildId: 'g',
    );
    final r = PlayerCharacter.fromMap(h.toMap());
    expect(r.bestRoom, 7);
    expect(r.tint, 'royal');
    expect(r.ownedTints, ['crimson', 'royal']);
    expect(r.guildId, 'g');
  });
}
