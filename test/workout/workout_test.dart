import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/main.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/screens/history_grouping.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('routine can be built with planned sets and started', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final routineRepository = DriftRoutineRepository(database);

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

    // Saving closes the editor and returns to the routines list instead of
    // leaving the Routines screen entirely.
    expect(find.widgetWithText(AppBar, 'Routines'), findsOneWidget);
    expect(find.byKey(const ValueKey('routine-Push day')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Workout'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-Push day')));
    await tester.pumpAndSettle();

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

    await revealWorkout(tester);
    final addSet = find.text('Add set');
    await tester.ensureVisible(addSet);
    await tester.pumpAndSettle();
    await tester.tap(addSet);
    await tester.pumpAndSettle();

    expect(find.text('3 sets'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reps-0-0')), '8');
    await tester.pumpAndSettle();

    final savedRoutine = (await routineRepository.loadRoutines()).single;
    expect(savedRoutine.name, 'Push day');
    expect(savedRoutine.visibility, ContentVisibility.friends);
    expect(savedRoutine.exercises.single.name, 'Barbell Bench Press');
    expect(savedRoutine.exercises.single.setCount, 2);

    await finishWorkout(tester);

    expect(find.byKey(const Key('save-as-routine-button')), findsOneWidget);
    expect(find.byKey(const Key('routine-source-label')), findsNothing);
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

  testWidgets('completed workout populates statistics overview', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    await revealWorkout(tester);
    final weight = find.byKey(const Key('weight-0-0'));
    await tester.ensureVisible(weight);
    await tester.pumpAndSettle();
    await tester.enterText(weight, '50');
    final reps = find.byKey(const Key('reps-0-0'));
    await tester.ensureVisible(reps);
    await tester.pumpAndSettle();
    await tester.enterText(reps, '5');
    await tester.pumpAndSettle();

    await finishWorkout(tester);
    expect(find.text('Bodyweight'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bodyweight-field')), '80');
    await tester.tap(find.byKey(const Key('bodyweight-save')));
    await tester.pumpAndSettle();

    await openSection(tester, 'statistics');

    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Working sets'), findsOneWidget);
    expect(find.text('Progression health'), findsOneWidget);
    expect(find.text('1 New'), findsOneWidget);
    expect(find.text('Muscle groups'), findsOneWidget);
    expect(find.byKey(const Key('muscle-group-Back')), findsOneWidget);

    final backGroup = find.byKey(const Key('muscle-group-Back'));
    await tester.ensureVisible(backGroup);
    await tester.pumpAndSettle();
    await tester.tap(backGroup);
    await tester.pumpAndSettle();

    expect(find.text('Pull-Up'), findsWidgets);
    expect(find.text('New'), findsWidgets);
    expect(find.textContaining('1 sessions'), findsOneWidget);

    await tester.tap(find.text('Pull-Up').first);
    await tester.pumpAndSettle();

    expect(find.text('3M'), findsOneWidget);
    expect(find.byKey(const Key('metric-switcher')), findsOneWidget);
    expect(find.byKey(const Key('exercise-progress-status')), findsOneWidget);
    expect(find.byKey(const Key('exercise-progress-bar-0')), findsOneWidget);
  });

  testWidgets('statistics opens personal records and logs a manual PR', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final repository = DriftWorkoutRepository(database);
    await repository.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
          ),
        ],
      ),
    );

    await openSection(tester, 'statistics');
    final recordsCard = find.byKey(const Key('statistics-records-card'));
    await tester.ensureVisible(recordsCard);
    await tester.pumpAndSettle();
    await tester.tap(recordsCard);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Personal records'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('1 set logged'), findsOneWidget);

    await tester.tap(find.text('Log manual PR'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('manual-pr-weight')), '120');
    await tester.tap(find.byKey(const Key('manual-pr-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Manual 1RM'), findsOneWidget);
  });

  testWidgets('last-time hints prefill an exercise', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Barbell Bench Press',
            sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    final bench = find.byKey(const Key('library-exercise-Barbell Bench Press'));
    await tester.ensureVisible(bench);
    await tester.pumpAndSettle();
    await tester.tap(bench);
    await tester.pumpAndSettle();

    await revealWorkout(tester);
    expect(find.byKey(const Key('last-hint-0-0')), findsOneWidget);
    expect(find.textContaining('Last: 60 kg × 8 @ RIR 2'), findsOneWidget);

    final useLast = find.byKey(const Key('use-last-time-0'));
    await tester.ensureVisible(useLast);
    await tester.pumpAndSettle();
    await tester.tap(useLast);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('weight-0-0')))
          .initialValue,
      '60',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('reps-0-0')))
          .initialValue,
      '8',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('rir-0-0')))
          .initialValue,
      '2',
    );
  });

  testWidgets('repeat last button restores the last workout', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Pull day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Pull-Up',
            sets: [
              WorkoutSet(weight: 50, reps: 5, rir: 1),
              WorkoutSet(weight: 45, reps: 7, rir: 2),
            ],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tap + to add your first exercise'), findsOneWidget);

    await tester.tap(find.byKey(const Key('repeat-last-workout-button')));
    await tester.pumpAndSettle();

    await revealWorkout(tester);
    expect(find.text('Repeated last workout'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 sets'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('weight-0-1')))
          .initialValue,
      '45',
    );
  });

  testWidgets('repeat last reports when there is no history', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('repeat-last-workout-button')));
    await tester.pumpAndSettle();

    expect(find.text('No completed workouts yet'), findsOneWidget);
    expect(find.text('Tap + to add your first exercise'), findsOneWidget);
  });

  testWidgets('history groups older workouts by week and month', (
    tester,
  ) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final now = DateTime.now();
    final twoWeeksAgo = now.subtract(const Duration(days: 14));
    final twoMonthsAgo = DateTime(now.year, now.month - 2, 15, 12);

    for (final entry in {
      'Today session': now,
      'Two weeks ago': twoWeeksAgo,
      'Two months ago': twoMonthsAgo,
    }.entries) {
      await repository.saveWorkout(
        Workout(name: entry.key, date: entry.value, exercises: []),
      );
    }

    await tester.pumpWidget(
      MainApp(
        repository: repository,
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('history-button')));
    await tester.pumpAndSettle();

    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Past weeks'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
    expect(find.text('Today session'), findsOneWidget);
    expect(find.text('Two weeks ago'), findsNothing);

    String dateKey(DateTime date) => '${date.year}-${date.month}-${date.day}';

    final week = startOfWeek(twoWeeksAgo);
    final weekTile = find.byKey(ValueKey('history-week-${dateKey(week)}'));
    await tester.ensureVisible(weekTile);
    await tester.pumpAndSettle();
    await tester.tap(weekTile);
    await tester.pumpAndSettle();

    expect(find.text('Two weeks ago'), findsOneWidget);
    expect(find.text('Two months ago'), findsNothing);

    final monthTile = find.byKey(
      ValueKey('history-month-${twoMonthsAgo.year}-${twoMonthsAgo.month}'),
    );
    await tester.ensureVisible(monthTile);
    await tester.pumpAndSettle();
    await tester.tap(monthTile);
    await tester.pumpAndSettle();

    final monthWeek = startOfWeek(twoMonthsAgo);
    final monthWeekTile = find.byKey(
      ValueKey('history-week-${dateKey(monthWeek)}'),
    );
    await tester.ensureVisible(monthWeekTile);
    await tester.pumpAndSettle();
    expect(monthWeekTile, findsOneWidget);

    await tester.tap(monthWeekTile);
    await tester.pumpAndSettle();

    expect(find.text('Two months ago'), findsOneWidget);
  });

  testWidgets('history workout sharing can be changed', (tester) async {
    final database = await pumpApp(tester);
    final repository = DriftWorkoutRepository(database);
    final workout = Workout(
      name: 'Shared session',
      date: DateTime.now(),
      exercises: [
        Exercise(
          name: 'Bench Press',
          sets: [WorkoutSet(weight: 80, reps: 5, rir: 2)],
        ),
      ],
    );
    await repository.saveWorkout(workout);

    await tester.tap(find.byKey(const Key('history-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shared session'));
    await tester.pumpAndSettle();

    expect(find.text('Shared with: Private · details visible'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-sharing-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-visibility')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Everyone').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-details')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Sharing updated'), findsOneWidget);
    expect(find.text('Shared with: Everyone · summary only'), findsOneWidget);

    final saved = (await repository.loadHistory()).single;
    expect(saved.visibility, ContentVisibility.everyone);
    expect(saved.showDetails, isFalse);
  });
}
