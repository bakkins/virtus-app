import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('last-time hints prefill an exercise', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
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
    await pumpApp(tester, existingDatabase: database);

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
}
