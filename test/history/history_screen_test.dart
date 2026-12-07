import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/screens/history_grouping.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('history groups older workouts by week and month', (
    tester,
  ) async {
    final database = db.AppDatabase(NativeDatabase.memory());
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
    await pumpApp(tester, existingDatabase: database);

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
    await repository.saveWorkout(
      Workout(
        name: 'Shared session',
        date: DateTime.now(),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 80, reps: 5, rir: 2)],
          ),
        ],
      ),
    );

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
