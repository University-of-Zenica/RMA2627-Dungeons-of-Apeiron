import 'package:dungeons_of_apeiron/app/apeiron_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    await tester.tap(find.widgetWithText(FilledButton, 'Register'));
    await tester.pumpAndSettle();

    expect(find.text('Create Your Hero'), findsOneWidget);
    await tester.tap(find.text('Mage'));
    await tester.enterText(find.byType(TextField), 'Aldric');
    await tester.tap(find.text('Create Hero'));
    await tester.pumpAndSettle();

    expect(find.text('Aldric, Level 1 Mage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
