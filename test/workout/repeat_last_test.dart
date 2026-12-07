import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('repeat last button restores the last workout', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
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
    await pumpApp(tester, existingDatabase: database);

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
}
