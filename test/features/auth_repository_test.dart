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

  test('five classes with distinct abilities', () {
    expect(CharacterClass.values, hasLength(5));
    expect(
      CharacterClass.values.map((c) => c.abilityName).toSet(),
      hasLength(5),
    );
  });
}
