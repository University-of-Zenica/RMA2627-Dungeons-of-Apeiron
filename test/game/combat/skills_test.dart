import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:flutter/widgets.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/gear.dart';
import 'package:dungeons_of_apeiron/game/combat/skills.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

void main() {
  testWidgets('every weapon skill and class move can be used', (tester) async {
    for (final w in kWeapons) {
      final game = ApeironGame(
        characterClass: w.owner!,
        attackPower: 10,
        maxMp: 400,
        gear: [w.id],
      );
      await startGame(tester, game);
      run(game, 2.6); // monsters wake up
      final skill = skillOf(w.id, w.owner!);
      expect(game.skill, skill);
      // Put the monsters in reach, a little in front of the hero.
      for (final (i, e) in game.enemies.indexed) {
        e.position.setFrom(
          game.player.position + game.player.aim * (30.0 + i * 8),
        );
      }
      final before = game.enemies.fold(0, (a, e) => a + e.hp);
      game.player.hp = game.player.maxHp;
      expect(game.useAbility(), isTrue, reason: skill.title);
      game.dodge();
      for (var i = 0; i < 90; i++) {
        game.player.hp = game.player.maxHp;
        game.update(1 / 30);
      }
      final after = game.enemies.fold(0, (a, e) => a + e.hp);
      const support = {
        Skill.bloodPact,
        Skill.riposte,
        Skill.incense,
        Skill.soulLantern,
        Skill.sanctuaryChime,
        Skill.mirrorSelf,
        Skill.winterSnare,
        Skill.glacialPrison,
      };
      if (!support.contains(skill) && game.enemies.isNotEmpty) {
        expect(after, lessThan(before), reason: '${skill.title} dealt nothing');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('statuses hold, blind and confuse monsters', (tester) async {
    final game = ApeironGame(characterClass: CharacterClass.healer);
    await startGame(tester, game);
    run(game, 2.6);
    final e = game.enemies.first;
    final at = e.position.clone();
    e
      ..root(2)
      ..blind(2)
      ..mark(2);
    run(game, 1);
    expect(e.position.distanceTo(at), lessThan(1));
    expect(e.isBlind && e.isMarked, isTrue);
    final hp = e.hp;
    game.strike(e, 100);
    expect(hp - e.hp, greaterThanOrEqualTo(130));
  });
}
