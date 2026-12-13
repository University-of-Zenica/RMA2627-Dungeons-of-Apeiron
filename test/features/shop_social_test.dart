import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/features/shop/data/payment_gateway.dart';
import 'package:dungeons_of_apeiron/features/social/data/social_repository.dart';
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
        avatarIndex: 0,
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

  test('hero map round-trips new fields', () {
    const h = PlayerCharacter(
      name: 'A',
      characterClass: CharacterClass.tank,
      avatarIndex: 1,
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
