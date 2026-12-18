import 'package:dungeons_of_apeiron/features/character/domain/character_class.dart';
import 'package:dungeons_of_apeiron/features/dungeon/presentation/game_screen.dart';
import 'package:dungeons_of_apeiron/game/apeiron_game.dart';
import 'package:dungeons_of_apeiron/game/art/sfx.dart';
import 'package:dungeons_of_apeiron/game/combat/run_save.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dungeons_of_apeiron/ui/widgets.dart';
import 'package:go_router/go_router.dart';

import '../game/game_helpers.dart';

void main() {
  ApeironBackdrop.animated = false;
  // No sound hardware here; the players' event streams cannot be mocked.
  Sfx.muted = true;
  late ProviderContainer box;
  late ApeironGame game;
  PlayerCharacter hero() => box.read(characterProvider)!;

  /// Opens the game screen on top of a menu page with a run paused at room 10.
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(2340, 1080);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    // There is no sound hardware in tests.
    for (final name in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      final channel = MethodChannel(name);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => null,
      );
    }
    box = ProviderContainer();
    addTearDown(box.dispose);
    final roster = box.read(rosterProvider.notifier)
      ..create(
        const PlayerCharacter(
          name: 'A',
          characterClass: CharacterClass.tank,
          country: 'X',
        ),
      );
    roster.update(
      hero().copyWith(
        run: const RunSave(
          seed: 5,
          room: 9,
          xp: 300,
          gold: 50,
          hp: 80,
          mp: 20,
          kills: 40,
        ),
      ),
    );
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('menu')),
        GoRoute(path: '/game', builder: (_, _) => const GameScreen()),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: box,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.push('/game');
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    tester.takeException(); // missing audio plugin
    game = tester
        .widget<GameWidget<ApeironGame>>(
          find.byWidgetPredicate((w) => w is GameWidget),
        )
        .game!;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Leave dungeon'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('leaving at the merchant keeps the run', (tester) async {
    await open(tester);
    expect(game.inShop, isTrue);
    await back(tester);
    expect(find.text('Leave the dungeon?'), findsOneWidget);
    await tapText(tester, 'Leave');
    expect(find.text('menu'), findsOneWidget);
    expect(hero().run!.room, 9);
    expect(hero().run!.gold, 50);
  });

  testWidgets('leaving elsewhere warns, then loses the run, not the Aperon', (
    tester,
  ) async {
    await open(tester);
    leaveRoom(game);
    expect(game.roomIndex, 10);
    clearRoom(game);
    expect(game.aperon, 1);
    await back(tester);
    expect(find.text('Your progress will be lost!'), findsOneWidget);
    await tapText(tester, 'Stay');
    expect(hero().run, isNotNull);
    expect(find.text('menu'), findsNothing);

    await back(tester);
    await tapText(tester, 'Leave and lose the run');
    expect(find.text('menu'), findsOneWidget);
    expect(hero().run, isNull);
    expect(hero().aperon, 1);
    expect(hero().bestRoom, 11);
  });
}
