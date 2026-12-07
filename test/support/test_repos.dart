import 'package:drift/native.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';

/// An in-memory database with the repositories used by unit tests.
///
/// Use one instance per test:
/// ```dart
/// late TestRepos repos;
/// setUp(() => repos = TestRepos());
/// tearDown(() => repos.close());
/// ```
class TestRepos {
  TestRepos() {
    workouts = DriftWorkoutRepository(database);
    statistics = DriftStatisticsRepository(database);
    settings = DriftSettingsRepository(database);
    routines = DriftRoutineRepository(database);
    profile = LocalProfileRepository(database);
  }

  final db.AppDatabase database = db.AppDatabase(NativeDatabase.memory());

  late final DriftWorkoutRepository workouts;
  late final DriftStatisticsRepository statistics;
  late final DriftSettingsRepository settings;
  late final DriftRoutineRepository routines;
  late final LocalProfileRepository profile;

  Future<void> close() => database.close();

  /// A small completed workout used across repository tests.
  Workout sampleWorkout() => Workout(
    name: 'Push day',
    date: DateTime(2026, 11, 20),
    exercises: [
      Exercise(
        name: 'Bench Press',
        sets: [
          WorkoutSet(weight: 60, reps: 8, rir: 2),
          WorkoutSet(weight: 60, reps: 7, rir: 3),
        ],
      ),
    ],
  );
}
