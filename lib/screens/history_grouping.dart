import 'package:virtus_app/models/workout.dart';

/// Workouts from the last 7 calendar days are shown individually.
const int recentHistoryDays = 7;

/// Workouts from the last 30 calendar days are grouped by week.
const int weeklyHistoryDays = 30;

/// A Monday-to-Sunday week of workouts.
class HistoryWeek {
  const HistoryWeek({required this.start, required this.workouts});

  /// Monday at local midnight.
  final DateTime start;
  final List<Workout> workouts;

  int get totalSets =>
      workouts.fold(0, (sum, workout) => sum + workout.performedSets);

  double get totalVolume =>
      workouts.fold(0.0, (sum, workout) => sum + workout.totalVolume);
}

/// A calendar month containing one or more weeks.
class HistoryMonth {
  const HistoryMonth({required this.month, required this.weeks});

  /// First day of the month at local midnight.
  final DateTime month;
  final List<HistoryWeek> weeks;

  int get workoutCount =>
      weeks.fold(0, (sum, week) => sum + week.workouts.length);

  int get totalSets => weeks.fold(0, (sum, week) => sum + week.totalSets);
}

/// History split into directly visible workouts, weekly groups and monthly
/// groups. Ordering is newest first at every level.
class HistorySections {
  const HistorySections({
    required this.recent,
    required this.recentWeeks,
    required this.months,
  });

  final List<Workout> recent;
  final List<HistoryWeek> recentWeeks;
  final List<HistoryMonth> months;

  bool get isEmpty => recent.isEmpty && recentWeeks.isEmpty && months.isEmpty;
}

HistorySections groupHistory(List<Workout> workouts, DateTime now) {
  final today = startOfDay(now);
  final recentStart = addDays(today, -(recentHistoryDays - 1));
  final weeklyStart = addDays(today, -(weeklyHistoryDays - 1));

  final ordered = [...workouts]..sort((a, b) => b.date.compareTo(a.date));

  final recent = <Workout>[];
  final recentWeekMap = <DateTime, List<Workout>>{};
  final monthMap = <DateTime, Map<DateTime, List<Workout>>>{};

  for (final workout in ordered) {
    final day = startOfDay(workout.date);

    if (!day.isBefore(recentStart)) {
      recent.add(workout);
    } else if (!day.isBefore(weeklyStart)) {
      recentWeekMap.putIfAbsent(startOfWeek(day), () => []).add(workout);
    } else {
      final weekStart = startOfWeek(day);
      // Assign a week to the month it starts in, so a week that spans a month
      // boundary is never split across two month groups.
      final month = DateTime(weekStart.year, weekStart.month);
      monthMap
          .putIfAbsent(month, () => {})
          .putIfAbsent(weekStart, () => [])
          .add(workout);
    }
  }

  final recentWeeks =
      recentWeekMap.entries
          .map(
            (entry) =>
                HistoryWeek(start: entry.key, workouts: List.of(entry.value)),
          )
          .toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  final months = monthMap.entries.map((entry) {
    final weeks =
        entry.value.entries
            .map(
              (week) =>
                  HistoryWeek(start: week.key, workouts: List.of(week.value)),
            )
            .toList()
          ..sort((a, b) => b.start.compareTo(a.start));
    return HistoryMonth(month: entry.key, weeks: weeks);
  }).toList()..sort((a, b) => b.month.compareTo(a.month));

  return HistorySections(
    recent: recent,
    recentWeeks: recentWeeks,
    months: months,
  );
}

/// Local midnight for [date], ignoring the time of day.
DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Adds calendar days without drifting across daylight-saving changes.
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

/// Monday at local midnight for the week containing [date].
DateTime startOfWeek(DateTime date) {
  final day = startOfDay(date);
  return addDays(day, -(day.weekday - DateTime.monday));
}
