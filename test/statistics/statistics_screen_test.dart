import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('a finished workout appears in the statistics overview', (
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
    await tester.enterText(find.byKey(const Key('weight-0-0')), '50');
    await tester.enterText(find.byKey(const Key('reps-0-0')), '5');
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
  });

  testWidgets('a muscle group opens exercise progress', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    final stats = DriftStatisticsRepository(database);
    await stats.ensureTemplate(
      name: 'Pull-Up',
      muscleGroup: 'Back',
      exerciseType: ExerciseType.bodyweight,
    );
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime.now(),
        bodyweight: 80,
        exercises: [
          Exercise(
            name: 'Pull-Up',
            exerciseType: ExerciseType.bodyweight,
            sets: [WorkoutSet(weight: 0, reps: 5, rir: 2)],
          ),
        ],
      ),
    );
    await pumpApp(tester, existingDatabase: database);

    await openSection(tester, 'statistics');
    final backGroup = find.byKey(const Key('muscle-group-Back'));
    await tester.drag(
      find.byKey(const Key('statistics-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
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
}
