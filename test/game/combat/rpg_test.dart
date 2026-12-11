import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/abilities.dart';
import 'package:dungeons_of_apeiron/game/combat/equipment.dart';
import 'package:dungeons_of_apeiron/game/combat/progression.dart';
import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ability rank rises every three levels and scales power', () {
    expect(abilityRank(1), 1);
    expect(abilityRank(3), 1);
    expect(abilityRank(4), 2);
    expect(abilityRank(7), 3);
    final a = kAbilities[CharacterClass.warrior]!;
    expect(rankedPower(a, 4), greaterThan(rankedPower(a, 1)));
    expect(rankedCooldown(a, 40), closeTo(a.cooldown * 0.6, 1e-9));
    expect(kAbilities.length, CharacterClass.values.length);
  });

  test('inventory equips, swaps and unequips', () {
    final inv = Inventory()
      ..add(0)
      ..add(1);
    inv.equip(0);
    expect(inv.bonus.attack, kEquipment[0].attack);
    inv.equip(1); // same slot: swaps
    expect(inv.bag, [0]);
    expect(inv.bonus.attack, kEquipment[1].attack);
    inv.unequip(EquipSlot.weapon);
    expect(inv.bag.length, 2);
    expect(inv.bonus.attack, 0);
  });

  test('gear drops are deterministic, valid and bosses always drop', () {
    for (var s = 0; s < 200; s++) {
      final a = GearTable.roll(SeededRandom(s), boss: true, room: 9);
      final b = GearTable.roll(SeededRandom(s), boss: true, room: 9);
      expect(a, b);
      expect(a, isNotNull);
      expect(a!, inInclusiveRange(0, kEquipment.length - 1));
    }
  });

  testWidgets('equipment changes stats; ability costs MP and hits enemies', (
    tester,
  ) async {
    final game = ApeironGame(characterClass: CharacterClass.warrior, maxMp: 40);
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    await tester.pump();

    final atk = game.player.attackPower;
    game.collect(const LootDrop(LootKind.item, 2)); // knight's sword
    game.equip(2);
    expect(game.player.attackPower, atk + kEquipment[2].attack);
    game.unequip(EquipSlot.weapon);
    expect(game.player.attackPower, atk);

    for (final e in game.enemies.toList()) {
      e.position.setFrom(game.player.position);
    }
    final hpBefore = game.enemies.map((e) => e.hp).reduce((a, b) => a + b);
    expect(game.useAbility(), isTrue);
    expect(game.player.mp, 40 - kAbilities[CharacterClass.warrior]!.mpCost);
    final hpAfter = game.enemies.isEmpty
        ? 0
        : game.enemies.map((e) => e.hp).reduce((a, b) => a + b);
    expect(hpAfter, lessThan(hpBefore));
    expect(game.useAbility(), isFalse); // cooldown
  });
}
