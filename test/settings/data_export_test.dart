import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/services/data_export_service.dart';

void main() {
  test('data export includes workouts, routines and templates', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    final workouts = DriftWorkoutRepository(database);
    final routines = DriftRoutineRepository(database);
    final statistics = DriftStatisticsRepository(database);
    final settings = DriftSettingsRepository(database);
    final profile = LocalProfileRepository(database);

    await workouts.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 12, 1),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
          ),
        ],
      ),
    );
    await routines.saveRoutine(
      Routine(
        name: 'Push day',
        exercises: [RoutineExercise(name: 'Bench Press', setCount: 3)],
      ),
    );
    await settings.saveGoals(const WeeklyGoals(workouts: 4));
    await settings.saveBodyweight(80.5);

    final json = await DataExportService(
      workouts: workouts,
      routines: routines,
      statistics: statistics,
      profile: profile,
      settings: settings,
    ).buildJson();

    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['workouts'], hasLength(1));
    expect(decoded['routines'], hasLength(1));
    expect(decoded['exerciseTemplates'], hasLength(1));
    expect((decoded['settings'] as Map)['weeklyWorkoutsGoal'], 4);
    expect((decoded['settings'] as Map)['bodyweight'], 80.5);
  });
}
