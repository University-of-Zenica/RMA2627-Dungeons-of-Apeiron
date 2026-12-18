import 'dart:async';
import 'dart:convert';

import 'package:dungeons_of_apeiron/features/auth/data/auth_repository.dart';
import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cloud storage that can be switched off, like a failing Firestore.
class _FlakyRepository implements CharacterRepository {
  HeroRoster stored = const HeroRoster();
  bool down = false;

  @override
  Future<HeroRoster> load(String uid) async {
    if (down) throw Exception('offline');
    return stored;
  }

  @override
  Future<void> save(String uid, HeroRoster roster) async {
    if (down) throw Exception('permission denied');
    stored = roster;
  }
}

/// Firestore while offline: loads nothing new, and writes never finish.
class _HangingRepository implements CharacterRepository {
  @override
  Future<HeroRoster> load(String uid) async => const HeroRoster();

  @override
  Future<void> save(String uid, HeroRoster roster) => Completer<void>().future;
}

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
    // Saved before the skill tree: the hero starts over.
    expect(r.active!.bestRoom, 0);
    expect(r.active!.aperon, 0);
    expect(HeroRoster.fromUser(null).heroes, isEmpty);
  });

  test('a co-op save and a fallen hero survive the round-trip', () {
    const save = CoopRunSave(
      id: 'c1',
      host: true,
      party: ['Borin', 'Cara'],
      run: RunSave(
        seed: 3,
        room: 9,
        xp: 1,
        gold: 2,
        hp: 0,
        mp: 4,
        kills: 5,
        dead: true,
      ),
    );
    const hero = PlayerCharacter(
      name: 'Aria',
      characterClass: CharacterClass.healer,
      country: 'Other',
    );
    final back = PlayerCharacter.fromMap(hero.withCoopRun(save).toMap());
    final c = back.coopRun('c1')!;
    expect(c.host, isTrue);
    expect(c.party, ['Borin', 'Cara']);
    expect(c.run.dead, isTrue);
    expect(c.run.room, 9);
    expect(back.withoutCoopRun('c1').coopRuns, isEmpty);
  });

  test('heroes kept on the device survive a failed cloud save', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cloud = _FlakyRepository();
    final repo = CachedCharacterRepository(cloud, prefs);
    const hero = PlayerCharacter(
      name: 'Aria',
      characterClass: CharacterClass.mage,
      country: 'Other',
      aperon: 7,
    );
    await repo.save('u1', const HeroRoster([hero], null, 1));
    // The next save does not reach the cloud (rules, app closed...).
    cloud.down = true;
    await repo.save('u1', HeroRoster([hero.copyWith(aperon: 50)], null, 2));
    cloud.down = false;
    final loaded = await repo.load('u1');
    expect(loaded.active?.aperon, 50);
    // ...and it is sent to the cloud again.
    await Future<void>.delayed(Duration.zero);
    expect(cloud.stored.active?.aperon, 50);
    // With the cloud unreachable the device copy is used.
    cloud.down = true;
    expect((await repo.load('u1')).active?.name, 'Aria');
  });

  test(
    'a cloud save that never answers does not hold back the device copy',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cloud = _HangingRepository();
      final container = ProviderContainer(
        overrides: [
          characterRepositoryProvider.overrideWithValue(
            CachedCharacterRepository(cloud, prefs),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container
          .read(authControllerProvider.notifier)
          .register('Hero', 'hang@test.dev', 'secret1');
      final roster = container.read(rosterProvider.notifier);
      roster.create(
        const PlayerCharacter(
          name: 'First',
          characterClass: CharacterClass.warrior,
          country: 'Other',
        ),
      );
      roster.create(
        const PlayerCharacter(
          name: 'Second',
          characterClass: CharacterClass.mage,
          country: 'Other',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      // A restart reads the device copy: both heroes are there.
      final uid = container.read(authControllerProvider)!.uid;
      final back = HeroRoster.fromUser(
        jsonDecode(prefs.getString('roster_$uid')!) as Map<String, dynamic>,
      );
      expect([for (final h in back.heroes) h.name], ['First', 'Second']);
    },
  );

  test('heroes survive a restart when the cloud refuses everything', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cloud = _FlakyRepository()..down = true;
    final auth = LocalDevAuthRepository();
    ProviderContainer start() => ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        characterRepositoryProvider.overrideWithValue(
          CachedCharacterRepository(cloud, prefs),
        ),
      ],
    );
    final first = start();
    await first
        .read(authControllerProvider.notifier)
        .register('Hero', 'refused@test.dev', 'secret1');
    first
        .read(rosterProvider.notifier)
        .create(
          const PlayerCharacter(
            name: 'Kept',
            characterClass: CharacterClass.mage,
            country: 'Other',
          ),
        );
    await Future<void>.delayed(Duration.zero);
    first.dispose();
    // The app is closed and opened again.
    final again = start();
    addTearDown(again.dispose);
    expect(await again.read(authControllerProvider.notifier).restore(), isTrue);
    expect(again.read(characterProvider)?.name, 'Kept');
  });

  test('the admin account has endless Aperon and stays signed in', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final auth = container.read(authControllerProvider.notifier);
    await auth.login(kAdminEmail, kAdminPassword);
    expect(container.read(authControllerProvider)!.isAdmin, isTrue);
    container
        .read(rosterProvider.notifier)
        .create(
          const PlayerCharacter(
            name: 'Tester',
            characterClass: CharacterClass.tank,
            country: 'Other',
          ),
        );
    expect(container.read(characterProvider)!.aperon, kAdminAperon);

    // A fresh start finds the session again.
    final again = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          container.read(authRepositoryProvider),
        ),
      ],
    );
    addTearDown(again.dispose);
    expect(await again.read(authControllerProvider.notifier).restore(), isTrue);
    await again.read(authControllerProvider.notifier).logout();
    expect(
      await again.read(authControllerProvider.notifier).restore(),
      isFalse,
    );
  });

  test('five classes with distinct abilities', () {
    expect(CharacterClass.values, hasLength(5));
    expect(
      CharacterClass.values.map((c) => c.abilityName).toSet(),
      hasLength(5),
    );
  });
}
