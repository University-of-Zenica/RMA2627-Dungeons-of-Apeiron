import 'package:dungeons_of_apeiron/features/social/data/guild_social_repository.dart';
import 'package:dungeons_of_apeiron/features/social/domain/invite_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var now = DateTime(2026, 12, 18, 12);
  DateTime clock() => now;
  void wait(int seconds) => now = now.add(Duration(seconds: seconds));

  group('InviteGuard', () {
    test('after cancelling, the same player waits a minute', () {
      final g = InviteGuard(clock: clock);
      expect(g.canInvite('ana'), isNull);
      g
        ..sent('ana')
        ..cancelled('ana');
      expect(g.canInvite('ana'), contains('Wait'));
      expect(g.canInvite('ivo'), isNull);
      wait(61);
      expect(g.canInvite('ana'), isNull);
    });

    test('at most five invites a minute', () {
      final g = InviteGuard(clock: clock);
      for (var i = 0; i < InviteGuard.perMinute; i++) {
        expect(g.canInvite('p$i'), isNull);
        g.sent('p$i');
      }
      expect(g.canInvite('p9'), contains('Too many'));
      wait(60);
      expect(g.canInvite('p9'), isNull);
    });

    test('the receiver is notified once a minute per sender', () {
      final g = InviteGuard(clock: clock);
      expect(g.shouldNotify('spammer'), isTrue);
      for (var i = 0; i < 20; i++) {
        wait(1);
        expect(g.shouldNotify('spammer'), isFalse);
      }
      expect(g.shouldNotify('friend'), isTrue);
      wait(60);
      expect(g.shouldNotify('spammer'), isTrue);
    });
  });

  group('ChatGuard', () {
    test('rejects empty and too long messages', () {
      final g = ChatGuard(clock: clock);
      expect(g.check('   '), isNotNull);
      expect(g.check('x' * (ChatGuard.maxLength + 1)), isNotNull);
      expect(g.check('Hello guild'), isNull);
    });

    test('slows down a flood', () {
      final g = ChatGuard(clock: clock);
      g.sent();
      expect(g.check('again'), isNotNull);
      for (var i = 0; i < ChatGuard.burst - 1; i++) {
        wait(2);
        expect(g.check('m$i'), isNull);
        g.sent();
      }
      wait(2);
      expect(g.check('one too many'), isNotNull);
      wait(15);
      expect(g.check('later'), isNull);
    });
  });

  test('one invite slot per pair: sending again replaces it', () async {
    final repo = LocalGuildSocialRepository();
    CoopInvite inv(String code) => CoopInvite(
      fromUid: 'a',
      fromName: 'A',
      toUid: 'b',
      code: code,
      createdAt: now,
    );
    await repo.putInvite(inv('AAAAA'));
    await repo.putInvite(inv('BBBBB'));
    final list = await repo.invitesFor('b').first;
    expect(list, hasLength(1));
    expect(list.single.code, 'BBBBB');
    await repo.setInviteStatus(list.single.id, InviteStatus.cancelled);
    expect(await repo.invitesFor('b').first, isEmpty);
  });

  test('chat keeps the newest fifty, oldest first', () async {
    final repo = LocalGuildSocialRepository();
    for (var i = 0; i < 60; i++) {
      await repo.send(
        'g',
        ChatMessage(uid: 'a', name: 'A', text: '$i', time: now),
      );
    }
    final list = await repo.chat('g').first;
    expect(list, hasLength(GuildSocialRepository.chatLimit));
    expect(list.first.text, '10');
    expect(list.last.text, '59');
  });
}
