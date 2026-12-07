import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('routine editor saves exercises with planned set counts', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('routines-button')));
    await tester.pumpAndSettle();
    expect(find.text('No routines yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-routine-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name-field')),
      'Push day',
    );

    await tester.tap(find.byKey(const Key('routine-visibility-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-routine-exercise-button')));
    await tester.pumpAndSettle();

    final bench = find.byKey(const Key('library-exercise-Barbell Bench Press'));
    await tester.ensureVisible(bench);
    await tester.pumpAndSettle();
    await tester.tap(bench);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('routine-exercise-Barbell Bench Press')),
      findsOneWidget,
    );

    final plus = find.byKey(const Key('set-count-plus-Barbell Bench Press'));
    await tester.ensureVisible(plus);
    await tester.pumpAndSettle();
    await tester.tap(plus);
    await tester.pumpAndSettle();

    expect(find.text('2 sets'), findsOneWidget);

    final save = find.byKey(const Key('save-routine-button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    // Saving closes the editor and returns to the routines list.
    expect(find.widgetWithText(AppBar, 'Routines'), findsOneWidget);
    expect(find.byKey(const ValueKey('routine-Push day')), findsOneWidget);
  });

  testWidgets('current workout can be saved as a routine', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-as-routine-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name-field')),
      'My routine',
    );
    await tester.tap(find.byKey(const Key('save-as-routine-confirm')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved as routine'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-My routine')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('starting a routine loads its planned sets', (tester) async {
    final database = await pumpApp(tester);
    await DriftRoutineRepository(database).saveRoutine(
      Routine(
        name: 'Push day',
        visibility: ContentVisibility.friends,
        exercises: [RoutineExercise(name: 'Barbell Bench Press', setCount: 2)],
      ),
    );

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-Push day')));
    await tester.pumpAndSettle();
    await revealWorkout(tester);

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Barbell Bench Press'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 sets'), findsOneWidget);
    expect(find.byKey(const Key('save-as-routine-button')), findsNothing);
    expect(find.text('From routine: Push day'), findsOneWidget);

    final addSet = find.text('Add set');
    await tester.ensureVisible(addSet);
    await tester.pumpAndSettle();
    await tester.tap(addSet);
    await tester.pumpAndSettle();

    expect(find.text('3 sets'), findsOneWidget);
  });

  testWidgets('finishing a routine workout clears the routine source', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    await DriftRoutineRepository(database).saveRoutine(
      Routine(
        name: 'Push day',
        exercises: [RoutineExercise(name: 'Barbell Bench Press', setCount: 1)],
      ),
    );

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-Push day')));
    await tester.pumpAndSettle();
    await revealWorkout(tester);

    final reps = find.byKey(const Key('reps-0-0'));
    await tester.ensureVisible(reps);
    await tester.pumpAndSettle();
    await tester.enterText(reps, '8');
    await tester.pumpAndSettle();

    await finishWorkout(tester);

    expect(find.byKey(const Key('save-as-routine-button')), findsOneWidget);
    expect(find.byKey(const Key('routine-source-label')), findsNothing);
  });
}
