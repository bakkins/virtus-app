class WeeklyGoals {
  const WeeklyGoals({required this.workouts});

  final int workouts;

  static const WeeklyGoals defaultGoals = WeeklyGoals(workouts: 3);
}
