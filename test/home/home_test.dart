import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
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

  testWidgets('first run onboarding saves goals and bodyweight', (
    tester,
  ) async {
    final database = await pumpApp(tester, enableOnboarding: true);

    expect(find.byKey(const Key('onboarding-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-get-started')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('onboarding-goal-field')), '4');
    await tester.enterText(
      find.byKey(const Key('onboarding-bodyweight-field')),
      '82.5',
    );
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding-screen')), findsNothing);
    final settings = DriftSettingsRepository(database);
    expect((await settings.loadGoals()).workouts, 4);
    expect(await settings.loadBodyweight(), 82.5);
    expect(await settings.isOnboardingComplete(), isTrue);
  });

  testWidgets('bottom navigation switches sections', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('bottom-navigation-bar')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-statistics')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Statistics'), findsOneWidget);
    expect(
      find.text('Complete a workout to start tracking progression.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('section-friends')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Friends'), findsOneWidget);
    expect(find.byKey(const Key('friends-tab-feed')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(find.text('Local SQLite database'), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-home')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Workout'), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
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

  testWidgets('exercise library picker adds an exercise without typing', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('exercise-search-field')), findsOneWidget);
    expect(find.byKey(const Key('muscle-chip-Chest')), findsOneWidget);
    expect(find.byKey(const Key('muscle-header-Chest')), findsOneWidget);

    await tester.tap(find.byKey(const Key('muscle-chip-Back')));
    await tester.pumpAndSettle();

    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    expect(pullUp, findsOneWidget);
    expect(
      find.byKey(const Key('library-exercise-Barbell Bench Press')),
      findsNothing,
    );

    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
    expect(find.text('1 set'), findsOneWidget);
  });

  testWidgets('custom exercise can still be created', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercise-search-field')),
      'My Lift',
    );
    await tester.pumpAndSettle();
    final createButton = find.byKey(const Key('create-custom-exercise'));
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    await tester.pumpAndSettle();
    expect(find.text('Create exercise'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-exercise-save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('My Lift'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('custom exercises can be deleted from the picker', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercise-search-field')),
      'My Lift',
    );
    await tester.pumpAndSettle();
    final createButton = find.byKey(const Key('create-custom-exercise'));
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    await tester.pumpAndSettle();
    expect(find.text('Create exercise'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-exercise-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    final deleteButton = find.byKey(const Key('delete-custom-My Lift'));
    expect(deleteButton, findsOneWidget);
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(find.text('Delete exercise?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(deleteButton, findsNothing);
    expect(find.byKey(const Key('muscle-header-Custom')), findsNothing);
  });
}
