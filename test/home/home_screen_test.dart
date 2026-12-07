import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('home screen smoke test', (tester) async {
    await pumpApp(tester);

    expect(find.text('Workout'), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
    expect(find.text('Weekly goals'), findsOneWidget);
    expect(find.text('Tap + to add your first exercise'), findsOneWidget);
    expect(find.text('Completed workouts'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
  });

  testWidgets('workout name can be edited', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('rename-workout-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('workout-name-field')),
      'Push day',
    );
    await tester.tap(find.byKey(const Key('workout-name-save')));
    await tester.pumpAndSettle();

    expect(find.text('Push day'), findsOneWidget);
  });

  testWidgets('app bar keeps workout actions on home only', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('history-button')), findsOneWidget);
    expect(find.byKey(const Key('finish-workout-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-button')), findsNothing);
    expect(find.byKey(const Key('finish-workout-button')), findsNothing);
  });
}
