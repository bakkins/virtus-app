import 'dart:convert';

import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';

class DataExportService {
  const DataExportService({
    required this.workouts,
    required this.routines,
    required this.statistics,
    required this.profile,
    required this.settings,
  });

  final WorkoutRepository workouts;
  final RoutineRepository routines;
  final StatisticsRepository statistics;
  final ProfileRepository profile;
  final SettingsRepository settings;

  Future<String> buildJson() async {
    final profileValue = await profile.load();
    final history = await workouts.loadHistory();
    final routineList = await routines.loadRoutines();
    final templates = await statistics.savedExercises();
    final manualPrs = await statistics.loadManualPrsForSync();
    final goals = await settings.loadGoals();
    final bodyweight = await settings.loadBodyweight();

    final payload = {
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'profile': profileValue.toJson(),
      'settings': {
        'weeklyWorkoutsGoal': goals.workouts,
        'bodyweight': bodyweight,
      },
      'workouts': history.map((workout) => workout.toJson()).toList(),
      'routines': [
        for (final routine in routineList)
          {
            'id': routine.id,
            'name': routine.name,
            'visibility': routine.visibility.value,
            'createdAt': routine.createdAt.toUtc().toIso8601String(),
            'updatedAt': routine.updatedAt.toUtc().toIso8601String(),
            'exercises': [
              for (final exercise in routine.exercises)
                {
                  'name': exercise.name,
                  'setCount': exercise.setCount,
                  'exerciseType': exercise.exerciseType?.value,
                },
            ],
          },
      ],
      'exerciseTemplates': [
        for (final template in templates)
          {
            'id': template.id,
            'name': template.name,
            'muscleGroup': template.muscleGroup,
            'exerciseType': template.exerciseType.value,
          },
      ],
      'manualPrs': [
        for (final pr in manualPrs)
          if (pr.deletedAt == null)
            {
              'id': pr.id,
              'exerciseName': pr.exerciseName,
              'repCount': pr.repCount,
              'weight': pr.weight,
              'date': pr.date.toUtc().toIso8601String(),
            },
      ],
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
