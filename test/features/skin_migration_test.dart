import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> saved(String? worn, List<String>? owned) => {
    'name': 'Old',
    'uiSkin': ?worn,
    'ownedSkins': ?owned,
  };

  test('new heroes start in dungeon stone', () {
    const h = PlayerCharacter(
      name: 'New',
      characterClass: CharacterClass.mage,
      country: 'Croatia',
    );
    expect(h.uiSkin, 'stone');
    expect(h.ownedSkins, ['stone']);
  });

  test(
    'a hero who only had the old wood default moves to stone, keeps wood',
    () {
      final h = PlayerCharacter.fromMap(saved('wood', ['wood']));
      expect(h.uiSkin, 'stone');
      expect(h.ownedSkins, containsAll(['stone', 'wood']));
    },
  );

  test('a hero who bought a skin keeps wearing it and gets stone', () {
    final h = PlayerCharacter.fromMap(saved('frost', ['wood', 'frost']));
    expect(h.uiSkin, 'frost');
    expect(h.ownedSkins, containsAll(['stone', 'wood', 'frost']));
  });

  test('stone owners are left alone', () {
    final h = PlayerCharacter.fromMap(saved('wood', ['wood', 'stone']));
    expect(h.uiSkin, 'wood');
    expect(h.ownedSkins, ['wood', 'stone']);
  });

  group('menu skins belong to the account', () {
    PlayerCharacter hero(String id, String worn, List<String> owned) =>
        PlayerCharacter(
          id: id,
          name: id,
          characterClass: CharacterClass.warrior,
          country: 'Croatia',
          uiSkin: worn,
          ownedSkins: owned,
        );

    test('a skin bought by one hero is owned by all', () {
      final roster = HeroRoster([
        hero('a', 'marble', ['stone', 'marble']),
        hero('b', 'stone', ['stone', 'frost']),
      ], 'a');
      expect(roster.ownedSkins, containsAll(['stone', 'marble', 'frost']));
      final shared = roster.withSkins();
      for (final h in shared.heroes) {
        expect(h.uiSkin, 'marble');
        expect(h.ownedSkins, containsAll(['stone', 'marble', 'frost']));
      }
    });

    test('wearing a skin puts it on every hero', () {
      final roster = HeroRoster([
        hero('a', 'stone', ['stone', 'wood']),
        hero('b', 'stone', ['stone']),
      ], 'b').withSkins(skin: 'wood');
      expect(roster.heroes.map((h) => h.uiSkin), everyElement('wood'));
    });
  });
}
