import 'package:dungeons_of_apeiron/features/auth/data/auth_repository.dart';
import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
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
      avatarIndex: 2,
      country: 'Croatia',
      level: 4,
      xp: 30,
      gold: 99,
    );
    final back = PlayerCharacter.fromMap(hero.toMap());
    expect(back.characterClass, CharacterClass.mage);
    expect(back.gold, 99);
    final repo = LocalCharacterRepository();
    await repo.save('u1', hero);
    expect((await repo.load('u1'))?.name, 'Aldric');
    expect(await repo.load('u2'), isNull);
  });

  test('five classes with distinct abilities', () {
    expect(CharacterClass.values, hasLength(5));
    expect(
      CharacterClass.values.map((c) => c.abilityName).toSet(),
      hasLength(5),
    );
  });
}
