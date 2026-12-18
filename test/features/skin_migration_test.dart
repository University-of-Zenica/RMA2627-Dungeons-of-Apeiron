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
}
