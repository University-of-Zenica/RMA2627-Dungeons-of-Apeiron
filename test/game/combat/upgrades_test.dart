import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/combat/gear.dart';
import 'package:dungeons_of_apeiron/game/combat/skills.dart';
import 'package:dungeons_of_apeiron/game/combat/upgrades.dart';
import 'package:dungeons_of_apeiron/game/world/test_room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every weapon has a full tree', () {
    for (final w in kWeapons) {
      final t = treeOf(w.id);
      expect(t, isNotNull, reason: w.id);
      expect(t!.nodes.length, 6, reason: w.id);
    }
    expect(
      TreeSlot.values.fold(0, (a, s) => a + s.cost),
      410,
      reason: 'one tree costs 410 Aperon',
    );
  });

  test('a weapon with no nodes is basic, all nodes give the full combo', () {
    final bow = gearById('a_bow')!;
    const none = HeroUpgrades();
    final basic = WeaponBuild(bow, none).style;
    expect(basic.combo.last.pierce, 0);
    expect(basic.combo.last.heavy, isFalse);
    expect(WeaponBuild(bow, HeroUpgrades.all).style.combo.last.pierce, 3);

    final machete = gearById('w_machete')!;
    expect(WeaponBuild(machete, none).style.combo.length, 3);
    expect(WeaponBuild(machete, HeroUpgrades.all).style.combo.length, 4);
  });

  test('nodes are bought in order and saved', () {
    var up = const HeroUpgrades();
    expect(up.canBuy('a_bow', TreeSlot.attack1), isFalse);
    expect(up.canBuy('a_bow', TreeSlot.trunk), isTrue);
    up = up.withNode('a_bow', TreeSlot.trunk).withRoot(RootKind.hp);
    expect(up.canBuy('a_bow', TreeSlot.attack1), isTrue);
    expect(up.canBuy('a_bow', TreeSlot.crown), isFalse);
    final back = HeroUpgrades.fromMap(up.toMap());
    expect(back.has('a_bow', TreeSlot.trunk), isTrue);
    expect(back.root(RootKind.hp), 1);
  });

  test('a fully grown special root plays like the old class moves', () {
    const old = {
      ClassMove.tumble: 1.0,
      ClassMove.charge: 2.4,
      ClassMove.bulwark: 3.0,
      ClassMove.blink: 2.0,
      ClassMove.wispForm: 2.2,
    };
    for (final e in old.entries) {
      expect(
        MoveTuning(e.key, kRootDepth).cooldown,
        closeTo(e.value, .001),
        reason: e.key.name,
      );
    }
    expect(MoveTuning(ClassMove.tumble, 0).strikes, isFalse);
    expect(MoveTuning(ClassMove.blink, 2).phases, isFalse);
    expect(MoveTuning(ClassMove.blink, 3).phases, isTrue);
  });

  test('heroes saved before the skill tree start over', () {
    final old = PlayerCharacter.fromMap({
      'name': 'Old',
      'class': 'mage',
      'aperon': 500,
      'level': 9,
      'gear': ['m_wand'],
    });
    expect(old.name, 'Old');
    expect(old.aperon, 0);
    expect(old.level, 1);
    expect(old.gear, isEmpty);
    final kept = PlayerCharacter.fromMap(old.copyWith(aperon: 40).toMap());
    expect(kept.aperon, 40);
  });

  test('phase step lands on a free tile inside the outer walls', () {
    final room = TestRoom.build();
    // Straight into the left wall: stops inside the room.
    final p = room.phaseSpot(const Offset(60, 200), const Offset(-200, 0), 10)!;
    expect(p.dx, greaterThanOrEqualTo(room.tileSize + 10));
    expect(room.hitsWall(p, 10), isFalse);
  });
}
