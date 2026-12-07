import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftWorkoutRepository repository;
  late DriftStatisticsRepository stats;
  late DriftSettingsRepository settings;
  late DriftRoutineRepository routines;
  late db.AppDatabase database;
  setUp(() {
    repos = TestRepos();
    repository = repos.workouts;
    stats = repos.statistics;
    settings = repos.settings;
    routines = repos.routines;
    database = repos.database;
  });
  tearDown(() => repos.close());

  Workout sampleWorkout() => repos.sampleWorkout();

  test(
    'deleting owner data clears local workouts, routines and settings',
    () async {
      await repository.saveWorkout(sampleWorkout());
      await routines.saveRoutine(
        Routine(
          name: 'Push day',
          exercises: [RoutineExercise(name: 'Bench Press')],
        ),
      );
      await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
      await settings.saveGoals(const WeeklyGoals(workouts: 5));
      await settings.saveBodyweight(80);
      await settings.completeOnboarding();

      await database.deleteOwnerData(localOwnerId);

      expect(await repository.loadHistory(), isEmpty);
      expect(await routines.loadRoutines(), isEmpty);
      expect(await stats.savedExercises(), isEmpty);
      expect((await settings.loadGoals()).workouts, 3);
      expect(await settings.loadBodyweight(), isNull);
    },
  );
}
