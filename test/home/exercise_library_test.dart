import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
import '../support/test_app.dart';

void main() {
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
