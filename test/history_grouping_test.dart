import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/screens/history_grouping.dart';

void main() {
  Workout workout(String name, DateTime date) =>
      Workout(name: name, date: date, exercises: []);

  group('groupHistory', () {
    final now = DateTime(2026, 12, 1, 10, 30);

    test('keeps the last seven days as individual workouts', () {
      final sections = groupHistory([
        workout('Today', DateTime(2026, 12, 1, 18)),
        workout('Six days ago', DateTime(2026, 11, 25, 8)),
        workout('Seven days ago', DateTime(2026, 11, 24, 8)),
      ], now);

      expect(sections.recent.map((w) => w.name), ['Today', 'Six days ago']);
      expect(sections.recentWeeks, hasLength(1));
      expect(sections.recentWeeks.single.start, DateTime(2026, 11, 23));
      expect(sections.months, isEmpty);
    });

    test('groups the last 30 days into weeks', () {
      final sections = groupHistory([
        workout('Two weeks ago', DateTime(2026, 11, 17, 8)),
        workout('Same week', DateTime(2026, 11, 19, 8)),
        workout('Three weeks ago', DateTime(2026, 11, 10, 8)),
        workout('Oldest week', DateTime(2026, 11, 3, 8)),
      ], now);

      expect(sections.recent, isEmpty);
      expect(sections.recentWeeks.map((w) => w.start), [
        DateTime(2026, 11, 16),
        DateTime(2026, 11, 9),
        DateTime(2026, 11, 2),
      ]);
      expect(sections.recentWeeks.first.workouts.map((w) => w.name), [
        'Same week',
        'Two weeks ago',
      ]);
      expect(sections.months, isEmpty);
    });

    test('groups older workouts into months containing weeks', () {
      final sections = groupHistory([
        workout('Thirty days ago', DateTime(2026, 11, 1, 8)),
        workout('October', DateTime(2026, 10, 31, 8)),
        workout('Earlier October', DateTime(2026, 10, 12, 8)),
      ], now);

      expect(sections.recent, isEmpty);
      expect(sections.recentWeeks, isEmpty);
      expect(sections.months.map((m) => m.month), [DateTime(2026, 10)]);

      final october = sections.months.single;
      expect(october.workoutCount, 3);
      expect(october.weeks.map((w) => w.start), [
        DateTime(2026, 10, 26),
        DateTime(2026, 10, 12),
      ]);
      // Weeks are assigned to the month they start in, so the week spanning
      // the October/November boundary is not split in two.
      expect(october.weeks.first.workouts.map((w) => w.name), [
        'Thirty days ago',
        'October',
      ]);
    });

    test('sorts input workouts newest first', () {
      final sections = groupHistory([
        workout('Older', DateTime(2026, 12, 1, 8)),
        workout('Newer', DateTime(2026, 12, 1, 18)),
      ], now);

      expect(sections.recent.map((w) => w.name), ['Newer', 'Older']);
    });

    test('reports empty history', () {
      expect(groupHistory(const [], now).isEmpty, isTrue);
    });
  });

  test('history counts performed sets, not unperformed planned sets', () {
    final workout = Workout(
      name: 'Push day',
      date: DateTime(2026, 12, 1),
      exercises: [
        Exercise(
          name: 'Bench Press',
          sets: [
            WorkoutSet(weight: 100, reps: 5, rir: 2),
            WorkoutSet(weight: 0, reps: 0, rir: 0),
          ],
        ),
      ],
    );

    final week = HistoryWeek(start: DateTime(2026, 12, 1), workouts: [workout]);
    expect(week.totalSets, 1);
    expect(workout.totalSets, 2);
  });

  test('startOfWeek returns Monday', () {
    expect(startOfWeek(DateTime(2026, 12, 1)), DateTime(2026, 11, 30));
    expect(startOfWeek(DateTime(2026, 11, 30)), DateTime(2026, 11, 30));
    expect(startOfWeek(DateTime(2026, 12, 6)), DateTime(2026, 11, 30));
  });
}
