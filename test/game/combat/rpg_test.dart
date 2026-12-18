import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/skills.dart';
import 'package:dungeons_of_apeiron/game/combat/attack_style.dart';
import 'package:dungeons_of_apeiron/game/combat/gear.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

void main() {
  test('skill rank rises every three levels and scales power', () {
    expect(skillRank(1), 1);
    expect(skillRank(3), 1);
    expect(skillRank(4), 2);
    expect(skillRank(7), 3);
    const a = Skill.whirlwind;
    expect(skillPower(a, 4), greaterThan(skillPower(a, 1)));
    expect(skillCooldown(a, 40), closeTo(a.cooldown * 0.6, 1e-9));
  });

  test('every weapon has its own skill and every class its own move', () {
    final skills = {for (final w in kWeapons) skillOf(w.id, w.owner!)};
    expect(skills.length, kWeapons.length);
    expect(skills, containsAll(Skill.values));
    expect(
      CharacterClass.values.map(ClassMove.of).toSet().length,
      CharacterClass.values.length,
    );
  });

  test('later weapons are sidegrades, not several times stronger', () {
    for (final c in CharacterClass.values) {
      final list = kWeapons.where((w) => w.owner == c).toList();
      final first = list.first.style!.dps;
      for (final w in list) {
        expect(w.style!.dps / first, lessThan(1.6), reason: w.name);
      }
    }
  });

  test('every class has 8 armors, 6 bought weapons, shared trinkets', () {
    expect(kGear.map((g) => g.id).toSet().length, kGear.length);
    for (final c in CharacterClass.values) {
      Iterable<GearItem> of(GearSlot s) =>
          kGear.where((g) => g.slot == s && g.owner == c);
      expect(of(GearSlot.armor).length, greaterThanOrEqualTo(8));
      expect(of(GearSlot.weapon).where((g) => g.price > 0).length, 6);
      expect(of(GearSlot.weapon).every((g) => g.style != null), isTrue);
      expect(starterWeapon(c).price, 0);
    }
    final trinkets = kGear.where((g) => g.slot == GearSlot.trinket);
    expect(trinkets.length, greaterThanOrEqualTo(10));
    expect(trinkets.every((g) => g.owner == null), isTrue);
    for (final g in kGear.where((g) => g.price > 0)) {
      expect(g.price, inInclusiveRange(15, 600), reason: g.id);
    }
  });

  test('damage reduction is capped at 60%', () {
    const s = GearStats(reduction: .5);
    expect((s + s).reduction, 0.6);
    for (final c in CharacterClass.values) {
      for (final a in kArmors.where((a) => a.owner == c)) {
        for (final t in kTrinkets) {
          final r = Loadout.of(c, [a.id, t.id]).stats.reduction;
          expect(r, lessThanOrEqualTo(0.6));
        }
      }
    }
  });

  test('a loadout ignores gear of other classes', () {
    final mage = starterWeapon(CharacterClass.mage).id;
    final l = Loadout.of(CharacterClass.warrior, [mage, 'nonsense']);
    expect(l.weapon.id, starterWeapon(CharacterClass.warrior).id);
  });

  testWidgets('worn gear changes stats; ability costs MP and hits enemies', (
    tester,
  ) async {
    final armor = kArmors.lastWhere((a) => a.owner == CharacterClass.warrior);
    final game = ApeironGame(
      characterClass: CharacterClass.warrior,
      maxMp: 40,
      gear: [armor.id],
    );
    await startGame(tester, game);
    expect(game.player.maxHp, 100 + armor.stats.hp);
    expect(game.player.stats.reduction, armor.stats.reduction);

    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    final hpBefore = game.enemies.map((e) => e.hp).reduce((a, b) => a + b);
    final mp = game.player.mp;
    expect(game.useAbility(), isTrue);
    expect(game.player.mp, mp - Skill.whirlwind.mp);
    final hpAfter = game.enemies.fold(0, (a, e) => a + e.hp);
    expect(hpAfter, lessThan(hpBefore));
    expect(game.useAbility(), isFalse); // cooldown
  });

  testWidgets('every weapon can be swung and its trait works', (tester) async {
    for (final w in kWeapons) {
      final game = ApeironGame(
        characterClass: w.owner!,
        attackPower: 10,
        gear: [w.id],
      );
      await startGame(tester, game);
      expect(game.player.style, same(w.style));
      final e = game.enemies.first;
      final hp = e.hp;
      for (var i = 0; i < 60; i++) {
        if (!e.isDead) {
          game.player.position.setFrom(e.position);
          game.player.position.x += 14;
        }
        game
          ..attack()
          ..update(1 / 30);
      }
      expect(e.isDead || e.hp < hp, isTrue, reason: w.id);
    }
    expect(
      kWeapons.map((w) => w.style!.trait).toSet(),
      WeaponTrait.values.toSet(),
    );
  });
}
