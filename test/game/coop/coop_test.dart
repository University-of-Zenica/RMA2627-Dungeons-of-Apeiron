import 'dart:async';

import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/combat/enemy_types.dart';
import 'package:dungeons_of_apeiron/game/combat/progression.dart';
import 'package:dungeons_of_apeiron/game/combat/utility_items.dart';
import 'package:dungeons_of_apeiron/game/components/pickup.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_link.dart';
import 'package:dungeons_of_apeiron/game/coop/coop_transport.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../game_helpers.dart';

Future<void> _frames(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  late List<ApeironGame> games;
  ApeironGame host() => games[0];
  ApeironGame guest() => games[1];
  var ended = false;
  var wiped = false;

  Future<void> start(
    WidgetTester tester, {
    int players = 2,
    List<CharacterClass>? classes,
  }) async {
    final ends = LoopbackTransport.group(players);
    ended = false;
    wiped = false;
    games = [
      for (var i = 0; i < players; i++)
        ApeironGame(
          seed: 7,
          attackPower: 999,
          characterClass: classes?[i] ?? CharacterClass.warrior,
          partyStart: players,
          coop: CoopLink(transport: ends[i], name: 'P$i'),
          onCoopEnd: () => ended = true,
          onPartyWiped: () => wiped = true,
        ),
    ];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            for (final g in games) Expanded(child: GameWidget(game: g)),
          ],
        ),
      ),
    );
    await _frames(tester, 6);
  }

  testWidgets('guest mirrors the host room and enemies', (tester) async {
    await start(tester);
    expect(host().enemies, isNotEmpty);
    expect(guest().enemies.length, host().enemies.length);
    expect(
      guest().enemies.map((e) => e.netId).toSet(),
      host().enemies.map((e) => e.netId).toSet(),
    );
    expect(host().remotes[1]!.visible, isTrue);
    expect(guest().remotes[0]!.visible, isTrue);
  });

  testWidgets('partners see each other with their own class and name', (
    tester,
  ) async {
    await start(tester, classes: [CharacterClass.warrior, CharacterClass.mage]);
    expect(host().remotes[1]!.heroClass, 'mage');
    expect(host().remotes[1]!.name, 'P1');
    expect(guest().remotes[0]!.heroClass, 'warrior');
  });

  testWidgets('guest hits are applied by the host and shared as XP', (
    tester,
  ) async {
    await start(tester);
    final before = guest().xpEarned;
    for (final e in guest().enemies.toList()) {
      e.position.setFrom(guest().player.position);
    }
    guest().attack();
    await _frames(tester, 6);
    expect(host().kills, greaterThan(0));
    expect(guest().xpEarned, greaterThan(before));
    expect(guest().enemies.length, host().enemies.length);
  });

  testWidgets('host clearing the room unlocks the guest doors', (tester) async {
    await start(tester);
    clearRoom(host());
    await _frames(tester, 8);
    expect(host().phase, RoomPhase.unlocked);
    expect(guest().phase, RoomPhase.unlocked);
    expect(guest().room.doorsLocked, isFalse);
  });

  testWidgets('either player reaching the exit moves both to the next room', (
    tester,
  ) async {
    await start(tester);
    clearRoom(host());
    await _frames(tester, 8);
    guest().player.position.setValues(
      guest().room.exit.center.dx,
      guest().room.exit.center.dy,
    );
    await _frames(tester, 10);
    expect(host().roomIndex, 1);
    expect(guest().roomIndex, 1);
    expect(guest().enemies.length, host().enemies.length);
  });

  testWidgets('three players: monsters get 2.25x health', (tester) async {
    await start(tester, players: 3);
    expect(host().partySize, 3);
    expect(host().partyScale, closeTo(2.25, 1e-9));
    final e = host().enemies.firstWhere((e) => e.elite == EliteKind.none);
    expect(
      e.maxHp,
      CombatMath.scale(e.type.hp, host().blueprint.difficulty * 2.25),
    );
    expect(guest().partySize, 3);
    expect(games[2].enemies.length, host().enemies.length);
    expect(games[2].remotes[1]!.visible, isTrue);
  });

  testWidgets('a guest who leaves lowers the scaling for the others', (
    tester,
  ) async {
    await start(tester, players: 3);
    unawaited(games[2].coop!.close());
    await _frames(tester, 3);
    expect(host().partySize, 2);
    expect(host().partyScale, closeTo(1.5, 1e-9));
    expect(host().remotes[2]!.gone, isTrue);
    expect(ended, isFalse);
  });

  testWidgets('gold is dropped for everyone, an item for one player only', (
    tester,
  ) async {
    await start(tester);
    final at = host().player.position.clone();
    guest().player.position.add(Vector2(0, 60));
    host()
      ..dropLoot(const LootDrop(LootKind.gold, 40), at, shareId: 'g')
      ..dropLoot(LootDrop.item(kUtilityItems.first), at, shareId: 'i');
    // Keep the host away from its own copies.
    host().player.position.add(Vector2(0, 60));
    await _frames(tester, 3);
    final mirrored = guest().world.children.whereType<Pickup>().toList();
    expect(mirrored.length, 2);
    expect(mirrored.where((p) => p.shareId != null).length, 1);

    final gold = guest().gold;
    guest().player.position.setFrom(at);
    await _frames(tester, 6);
    expect(guest().gold, greaterThan(gold));
    expect(guest().bag.countOf(kUtilityItems.first.id), 1);
    // The host still has its own gold, but the item is gone.
    final left = host().world.children.whereType<Pickup>().toList();
    expect(left.length, 1);
    expect(left.single.drop.kind, LootKind.gold);
    expect(host().bag.countOf(kUtilityItems.first.id), 0);
  });

  testWidgets('a superboss kill revives fallen partners', (tester) async {
    await start(tester);
    guest().player.hp = 0;
    await _frames(tester, 3);
    expect(host().remotes[1]!.dead, isTrue);
    host().coop!.sendRevive();
    await _frames(tester, 3);
    expect(guest().player.isDead, isFalse);
    expect(guest().player.hp, (guest().player.maxHp * 0.5).round());
  });

  testWidgets('the fallen hero watches a standing partner', (tester) async {
    await start(tester);
    guest().player.hp = 0;
    await _frames(tester, 2);
    expect(guest().spectateTarget?.slot, 0);
    expect(guest().spectatingName, 'P0');
  });

  testWidgets('the session ends when every hero has fallen', (tester) async {
    await start(tester);
    guest().player.hp = 0;
    await _frames(tester, 3);
    expect(wiped, isFalse);
    host().player.hp = 0;
    await _frames(tester, 3);
    expect(wiped, isTrue);
  });

  testWidgets('guest is told when the host leaves', (tester) async {
    await start(tester);
    unawaited(host().coop!.close());
    await _frames(tester, 3);
    expect(ended, isTrue);
  });

  testWidgets('god mode keeps the hero unhurt', (tester) async {
    await start(tester);
    final p = host().player;
    host().godMode = true;
    expect(p.takeDamage(500), isFalse);
    expect(p.hp, p.maxHp);
    host().godMode = false;
    expect(p.takeDamage(5), isTrue);
  });
}
