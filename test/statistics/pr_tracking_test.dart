import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('personal records can choose tracked exercises', (tester) async {
    final database = await pumpApp(tester);
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Full body',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Barbell Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
          ),
          Exercise(
            name: 'Barbell Curl',
            sets: [WorkoutSet(weight: 30, reps: 10, rir: 1)],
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

    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('Barbell Curl'), findsNothing);
    expect(find.text('100 kg'), findsOneWidget);
    expect(find.text('5 reps'), findsOneWidget);
    expect(find.text('Best e1RM'), findsNothing);

    await tester.tap(find.byKey(const Key('manage-tracked-prs')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tracked-prs-list')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tracked-prs-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracked-prs-save')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('No tracked exercises have logged sets yet'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('manage-tracked-prs-empty')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracked-pr-barbell curl')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracked-prs-save')));
    await tester.pumpAndSettle();

    expect(find.text('Barbell Curl'), findsOneWidget);
    expect(find.text('30 kg'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsNothing);
  });
}
