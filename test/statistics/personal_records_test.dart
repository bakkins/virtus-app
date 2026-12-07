import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import '../support/test_app.dart';

Future<db.AppDatabase> _pumpWithBenchPress(WidgetTester tester) async {
  final database = db.AppDatabase(NativeDatabase.memory());
  await DriftWorkoutRepository(database).saveWorkout(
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
  await pumpApp(tester, existingDatabase: database);
  await openSection(tester, 'statistics');
  return database;
}

Future<void> _openPersonalRecords(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const Key('statistics-list')),
    const Offset(0, -600),
  );
  await tester.pumpAndSettle();
  final recordsCard = find.byKey(const Key('statistics-records-card'));
  await tester.ensureVisible(recordsCard);
  await tester.pumpAndSettle();
  await tester.tap(recordsCard);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('personal records show the best set for each exercise', (
    tester,
  ) async {
    await _pumpWithBenchPress(tester);
    await _openPersonalRecords(tester);

    expect(find.widgetWithText(AppBar, 'Personal records'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('1 set logged'), findsOneWidget);
  });

  testWidgets('logs a manual PR', (tester) async {
    await _pumpWithBenchPress(tester);
    await _openPersonalRecords(tester);

    await tester.tap(find.text('Log manual PR'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('manual-pr-weight')), '120');
    await tester.tap(find.byKey(const Key('manual-pr-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Manual 1RM'), findsOneWidget);
  });
}
