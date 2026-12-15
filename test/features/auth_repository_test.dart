import 'package:dungeons_of_apeiron/features/auth/data/auth_repository.dart';
import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalDevAuthRepository', () {
    test('register then login succeeds', () async {
      final repo = LocalDevAuthRepository();
      await repo.register('Hero', 'hero@test.dev', 'secret1');
      final user = await repo.login('HERO@test.dev', 'secret1');
      expect(user.username, 'Hero');
    });

    test('rejects duplicate email, short password and bad login', () async {
      final repo = LocalDevAuthRepository();
      await repo.register('Hero', 'hero@test.dev', 'secret1');
      expect(
        () => repo.register('Other', 'hero@test.dev', 'secret1'),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => repo.register('Other', 'b@test.dev', '123'),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => repo.login('hero@test.dev', 'wrong'),
        throwsA(isA<AuthException>()),
      );
    });
  });

  test('hero survives map round-trip and local repository', () async {
    const hero = PlayerCharacter(
      name: 'Aldric',
      characterClass: CharacterClass.mage,
      country: 'Croatia',
      level: 4,
      aperon: 99,
      worn: ['coin'],
      run: RunSave(
        seed: 8,
        room: 19,
        xp: 1,
        gold: 2,
        hp: 3,
        mp: 4,
        kills: 5,
        items: {'heal': 2},
      ),
    );
    final back = PlayerCharacter.fromMap(hero.toMap());
    expect(back.characterClass, CharacterClass.mage);
    expect(back.aperon, 99);
    expect(back.worn, ['coin']);
    expect(back.run!.toMap(), hero.run!.toMap());
    final repo = LocalCharacterRepository();
    await repo.save('u1', const HeroRoster([hero]));
    expect((await repo.load('u1')).active?.name, 'Aldric');
    expect((await repo.load('u2')).heroes, isEmpty);
  });

  test('an account with the old single hero is migrated', () {
    final r = HeroRoster.fromUser({
      'hero': {'name': 'Old', 'class': 'tank', 'gold': 50, 'bestRoom': 9},
    });
    expect(r.active!.name, 'Old');
    expect(r.active!.bestRoom, 9);
    expect(r.active!.aperon, 0);
    expect(HeroRoster.fromUser(null).heroes, isEmpty);
  });

  test('five classes with distinct abilities', () {
    expect(CharacterClass.values, hasLength(5));
    expect(
      CharacterClass.values.map((c) => c.abilityName).toSet(),
      hasLength(5),
    );
  });
}
