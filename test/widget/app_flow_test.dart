import 'package:dungeons_of_apeiron/app/apeiron_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dungeons_of_apeiron/ui/widgets.dart';

void main() {
  ApeironBackdrop.animated = false;
  testWidgets('register, create hero and reach home in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2340, 1080);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: ApeironApp()));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);

    await tester.tap(find.text('No account? Register'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Hero');
    await tester.enterText(fields.at(1), 'hero@test.dev');
    await tester.enterText(fields.at(2), 'secret1');
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(find.text('CREATE YOUR HERO'), findsOneWidget);
    await tester.tap(find.text('Mage'));
    await tester.enterText(find.byType(TextField), 'Aldric');
    await tester.tap(find.text('Create Hero'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Aldric'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The new screens fit a phone without overflowing.
    Future<void> visit(String button, List<String> shows) async {
      await tester.ensureVisible(find.text(button));
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      for (final text in shows) {
        expect(find.textContaining(text), findsWidgets, reason: button);
      }
      expect(tester.takeException(), isNull, reason: button);
    }

    Future<void> back() async {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await visit('Heroes', ['Aldric', 'New hero', 'Best room 0']);
    await back();
    await visit('Shop', ['0 Aperon', 'Colours']);
    await tester.tap(find.text('Menu Skins'));
    await tester.pumpAndSettle();
    expect(find.text('Dungeon Stone'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'skins');
    await back();
    await visit('Leaderboard', ['Room']);
    await back();
    await visit('Profile', ['Aldric']);
    await back();
    await visit('Guilds', ['members']);
    await back();
    await visit('Co-op', ['Host a room']);
    await back();
    await visit('Armory', ['EQUIPPED', 'Attack']);
    for (final tab in ['Armor', 'Trinkets']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
