import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_template.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftWorkoutRepository repository;
  late DriftStatisticsRepository stats;
  late DriftRoutineRepository routines;
  setUp(() {
    repos = TestRepos();
    repository = repos.workouts;
    stats = repos.statistics;
    routines = repos.routines;
  });
  tearDown(() => repos.close());

  Workout sampleWorkout() => repos.sampleWorkout();

  test('routine sync list includes tombstones', () async {
    final routine = Routine(
      name: 'Pull day',
      exercises: [RoutineExercise(name: 'Pull-Up', setCount: 4)],
    );
    await routines.saveRoutine(routine);

    var syncable = await routines.loadRoutinesForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.deletedAt, isNull);
    expect(syncable.single.exercises.single.setCount, 4);

    await routines.deleteRoutine(routine.id);

    syncable = await routines.loadRoutinesForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.deletedAt, isNotNull);
    expect(await routines.loadRoutines(), isEmpty);
  });

  test('replacing a synced routine rewrites its exercise tree', () async {
    final original = Routine(
      name: 'Legs',
      exercises: [RoutineExercise(name: 'Squat', setCount: 3)],
    );
    await routines.saveRoutine(original);

    final incoming = Routine(
      id: original.id,
      name: 'Synced legs',
      createdAt: original.createdAt,
      updatedAt: DateTime(2026, 12, 4, 12),
      visibility: ContentVisibility.everyone,
      exercises: [
        RoutineExercise(name: 'Leg Press', setCount: 5),
        RoutineExercise(name: 'Calf Raise', setCount: 2),
      ],
    );
    await routines.replaceSyncedRoutine(incoming);

    final loaded = await routines.loadRoutines();
    expect(loaded, hasLength(1));
    expect(loaded.single.name, 'Synced legs');
    expect(loaded.single.updatedAt, DateTime(2026, 12, 4, 12));
    expect(loaded.single.visibility, ContentVisibility.everyone);
    expect(loaded.single.exercises.map((e) => e.name).toList(), [
      'Leg Press',
      'Calf Raise',
    ]);
    expect(loaded.single.exercises.map((e) => e.setCount).toList(), [5, 2]);
  });

  test('routine visibility persists and appears in the sync list', () async {
    final routine = Routine(
      name: 'Shared legs',
      visibility: ContentVisibility.friends,
      exercises: [RoutineExercise(name: 'Squat', setCount: 3)],
    );
    await routines.saveRoutine(routine);

    final loaded = (await routines.loadRoutines()).single;
    expect(loaded.visibility, ContentVisibility.friends);

    final syncable = (await routines.loadRoutinesForSync()).single;
    expect(syncable.visibility, ContentVisibility.friends);
  });

  test('template sync list includes tombstones', () async {
    await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
    final template = (await stats.savedExercises()).single;

    var syncable = await stats.loadTemplatesForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.normalizedName, 'bench press');
    expect(syncable.single.category, 'Chest');
    expect(syncable.single.deletedAt, isNull);

    await stats.deleteTemplate(template.id);

    syncable = await stats.loadTemplatesForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.id, template.id);
    expect(syncable.single.deletedAt, isNotNull);
  });

  test('replacing a synced template merges by normalized name', () async {
    await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
    final local = (await stats.savedExercises()).single;

    await stats.replaceSyncedTemplate(
      ExerciseTemplate(
        id: 'remote-template-id',
        name: 'Bench Press',
        normalizedName: 'bench press',
        category: 'Chest',
        createdAt: DateTime(2026, 11, 1),
        updatedAt: DateTime(2026, 12, 4),
      ),
    );

    final merged = (await stats.savedExercises()).single;
    expect(merged.id, local.id);

    await stats.replaceSyncedTemplate(
      ExerciseTemplate(
        id: 'remote-template-id',
        name: 'Bench Press',
        normalizedName: 'bench press',
        category: 'Chest',
        createdAt: DateTime(2026, 11, 1),
        updatedAt: DateTime(2026, 12, 5),
        deletedAt: DateTime(2026, 12, 5),
      ),
    );

    expect(await stats.savedExercises(), isEmpty);
  });

  test('manual PR sync list includes tombstones', () async {
    await repository.saveWorkout(sampleWorkout());
    final template = (await stats.savedExercises()).single;
    final manual = await stats.addManualPr(
      templateId: template.id,
      repCount: 5,
      weight: 80,
    );

    var syncable = await stats.loadManualPrsForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.id, manual.id);
    expect(syncable.single.exerciseName, 'Bench Press');
    expect(syncable.single.normalizedName, 'bench press');
    expect(syncable.single.deletedAt, isNull);

    await stats.deleteManualPr(manual.id);

    syncable = await stats.loadManualPrsForSync();
    expect(syncable, hasLength(1));
    expect(syncable.single.id, manual.id);
    expect(syncable.single.deletedAt, isNotNull);
    expect(await stats.manualPrs(template.id), isEmpty);
  });

  test('replacing a synced manual PR creates and tombstones it', () async {
    await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
    final template = (await stats.savedExercises()).single;

    await stats.replaceSyncedManualPr(
      ManualPrSyncRecord(
        id: 'remote-pr',
        exerciseName: 'Bench Press',
        normalizedName: 'bench press',
        repCount: 5,
        weight: 90,
        date: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3),
      ),
    );

    var prs = await stats.manualPrs(template.id);
    expect(prs, hasLength(1));
    expect(prs.single.id, 'remote-pr');
    expect(prs.single.weight, 90);

    await stats.replaceSyncedManualPr(
      ManualPrSyncRecord(
        id: 'remote-pr',
        exerciseName: 'Bench Press',
        normalizedName: 'bench press',
        repCount: 5,
        weight: 90,
        date: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 4),
        deletedAt: DateTime(2026, 12, 4),
      ),
    );

    prs = await stats.manualPrs(template.id);
    expect(prs, isEmpty);
  });

  test('completed sync list includes deleted workout tombstones', () async {
    final workout = sampleWorkout();
    await repository.saveWorkout(workout);
    await repository.deleteWorkout(workout.id);

    final syncable = await repository.loadCompletedForSync();

    expect(syncable, hasLength(1));
    expect(syncable.single.id, workout.id);
    expect(syncable.single.deletedAt, isNotNull);
    expect(await repository.loadHistory(), isEmpty);
  });

  test(
    'replacing a synced workout overwrites the local workout tree',
    () async {
      final original = sampleWorkout();
      await repository.saveWorkout(original);

      final incoming = Workout(
        id: original.id,
        name: 'Synced push day',
        date: DateTime(2026, 12, 1, 9),
        createdAt: original.createdAt,
        updatedAt: DateTime(2026, 12, 1, 10),
        exercises: [
          Exercise(
            name: 'Squat',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 1)],
          ),
        ],
      );

      await repository.replaceSyncedWorkout(incoming);

      final history = await repository.loadHistory();
      expect(history, hasLength(1));
      expect(history.single.name, 'Synced push day');
      expect(history.single.exercises.single.name, 'Squat');
      expect(history.single.exercises.single.sets.single.weight, 100);
    },
  );
}
