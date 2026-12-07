import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_template.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';

void main() {
  late db.AppDatabase database;
  late DriftWorkoutRepository repository;
  late DriftStatisticsRepository stats;
  late DriftSettingsRepository settings;
  late DriftRoutineRepository routines;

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

  setUp(() {
    database = db.AppDatabase(NativeDatabase.memory());
    repository = DriftWorkoutRepository(database);
    stats = DriftStatisticsRepository(database);
    settings = DriftSettingsRepository(database);
    routines = DriftRoutineRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('saveCurrent and loadCurrent round-trip', () async {
    await repository.saveCurrent(sampleWorkout());

    final loaded = await repository.loadCurrent();

    expect(loaded, isNotNull);
    expect(loaded!.name, 'Push day');
    expect(loaded.exercises.single.name, 'Bench Press');
    expect(loaded.exercises.single.sets.length, 2);
  });

  test('loaded empty draft accepts new exercises', () async {
    await repository.saveCurrent(
      Workout(name: 'Empty', date: DateTime(2026, 11, 20), exercises: const []),
    );

    final loaded = await repository.loadCurrent();
    expect(loaded, isNotNull);

    loaded!.exercises.add(
      Exercise(
        name: 'Bench Press',
        sets: [WorkoutSet(weight: 0, reps: 0, rir: 0)],
      ),
    );
    expect(loaded.exercises, hasLength(1));
  });

  test('saveCurrent updates a draft in place and removes stale rows', () async {
    final firstSet = WorkoutSet(weight: 60, reps: 8, rir: 2);
    final staleSet = WorkoutSet(weight: 50, reps: 10, rir: 3);
    final exercise = Exercise(name: 'Bench Press', sets: [firstSet, staleSet]);
    final workout = Workout(
      name: 'Draft',
      date: DateTime(2026, 12, 1),
      exercises: [exercise],
    );

    await repository.saveCurrent(workout);

    firstSet.reps = 9;
    exercise.sets = [firstSet];
    await repository.saveCurrent(workout);

    final loaded = await repository.loadCurrent();
    expect(loaded, isNotNull);
    expect(loaded!.id, workout.id);
    expect(loaded.exercises.single.id, exercise.id);
    expect(loaded.exercises.single.sets.single.id, firstSet.id);
    expect(loaded.exercises.single.sets.single.reps, 9);
    expect(loaded.exercises.single.sets, hasLength(1));
  });

  test('finishing moves workout into history', () async {
    final workout = sampleWorkout();
    await repository.saveCurrent(workout);
    await repository.saveWorkout(workout);
    await repository.saveCurrent(
      Workout(
        name: "Today's workout",
        date: DateTime.now(),
        exercises: const [],
      ),
    );

    final history = await repository.loadHistory();

    expect(history, hasLength(1));
    expect(history.single.name, 'Push day');
    expect((await repository.loadCurrent())!.exercises, isEmpty);
  });

  test('delete excludes workout from history', () async {
    final workout = sampleWorkout();
    await repository.saveWorkout(workout);
    await repository.deleteWorkout(workout.id);

    expect(await repository.loadHistory(), isEmpty);
  });

  test('workout sharing settings persist and can be updated', () async {
    final workout = Workout(
      name: 'Shared day',
      date: DateTime(2026, 11, 21),
      visibility: ContentVisibility.friends,
      showDetails: false,
      exercises: [
        Exercise(
          name: 'Squat',
          sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
        ),
      ],
    );

    await repository.saveWorkout(workout);
    var loaded = (await repository.loadHistory()).single;
    expect(loaded.visibility, ContentVisibility.friends);
    expect(loaded.showDetails, isFalse);

    await repository.updateWorkoutSharing(
      workout.id,
      visibility: ContentVisibility.everyone,
      showDetails: true,
    );

    loaded = (await repository.loadHistory()).single;
    expect(loaded.visibility, ContentVisibility.everyone);
    expect(loaded.showDetails, isTrue);
  });

  test('visibility rules allow owner friends and everyone', () {
    expect(
      visibilityAllows(
        visibility: ContentVisibility.private,
        isOwner: true,
        isFriend: false,
      ),
      isTrue,
    );
    expect(
      visibilityAllows(
        visibility: ContentVisibility.private,
        isOwner: false,
        isFriend: true,
      ),
      isFalse,
    );
    expect(
      visibilityAllows(
        visibility: ContentVisibility.friends,
        isOwner: false,
        isFriend: true,
      ),
      isTrue,
    );
    expect(
      visibilityAllows(
        visibility: ContentVisibility.friends,
        isOwner: false,
        isFriend: false,
      ),
      isFalse,
    );
    expect(
      visibilityAllows(
        visibility: ContentVisibility.everyone,
        isOwner: false,
        isFriend: false,
      ),
      isTrue,
    );
  });

  test('saving creates a reusable exercise template and stats', () async {
    await repository.saveWorkout(sampleWorkout());

    final saved = await stats.savedExercises();
    expect(saved, hasLength(1));
    expect(saved.single.name, 'Bench Press');

    final history = await stats.exerciseHistory(saved.single.id);
    expect(history, hasLength(2));
    expect(history.first.volume, 60 * 8);
  });

  test(
    'last session returns the newest completed sets for an exercise',
    () async {
      await repository.saveWorkout(sampleWorkout());
      await repository.saveWorkout(
        Workout(
          name: 'Push day again',
          date: DateTime(2026, 11, 22),
          exercises: [
            Exercise(
              name: 'Bench Press',
              sets: [
                WorkoutSet(weight: 70, reps: 6, rir: 1),
                WorkoutSet(weight: 65, reps: 7, rir: 2),
              ],
            ),
          ],
        ),
      );

      final template = (await stats.savedExercises()).single;
      final last = await stats.lastSessionForExercise(template.id);

      expect(last, isNotNull);
      expect(last!.workoutName, 'Push day again');
      expect(last.date, DateTime(2026, 11, 22));
      expect(last.sets, hasLength(2));
      expect(last.sets.first.weight, 70);
      expect(last.sets.first.reps, 6);
      expect(last.sets.first.rir, 1);
      expect(last.sets.last.weight, 65);
      expect(last.sets.last.reps, 7);
    },
  );

  test('deleted workouts are skipped by last-session lookup', () async {
    await repository.saveWorkout(sampleWorkout());
    final newer = Workout(
      name: 'Push day again',
      date: DateTime(2026, 11, 22),
      exercises: [
        Exercise(
          name: 'Bench Press',
          sets: [WorkoutSet(weight: 70, reps: 6, rir: 1)],
        ),
      ],
    );
    await repository.saveWorkout(newer);
    await repository.deleteWorkout(newer.id);

    final template = (await stats.savedExercises()).single;
    final last = await stats.lastSessionForExercise(template.id);

    expect(last, isNotNull);
    expect(last!.workoutName, 'Push day');
    expect(last.sets, hasLength(2));
    expect(last.sets.first.weight, 60);
  });

  test('exercise templates keep their dominant muscle group', () async {
    await stats.ensureTemplate(
      name: 'Barbell Bench Press',
      muscleGroup: 'Chest',
    );
    await stats.ensureTemplate(
      name: 'Barbell Bench Press',
      muscleGroup: 'Chest',
    );

    final saved = await stats.savedExercises();

    expect(saved, hasLength(1));
    expect(saved.single.name, 'Barbell Bench Press');
    expect(saved.single.muscleGroup, 'Chest');
  });

  test('weekly goal queries use this week completed workouts', () async {
    final workout = Workout(
      name: 'Push day',
      date: DateTime.now(),
      exercises: [
        Exercise(
          name: 'Bench Press',
          sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
        ),
      ],
    );
    await repository.saveWorkout(workout);

    expect(await stats.workoutsThisWeek(), 1);
  });

  test('statistics overview tracks strength volume and progression', () async {
    await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
    final now = DateTime.now();
    await repository.saveWorkout(
      Workout(
        name: 'Session 1',
        date: now.subtract(const Duration(minutes: 10)),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 3, rir: 2)],
          ),
        ],
      ),
    );
    await repository.saveWorkout(
      Workout(
        name: 'Session 2',
        date: now,
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 4, rir: 2)],
          ),
        ],
      ),
    );

    final overview = await stats.statisticsOverview();
    final exercise = overview.exercises.single;

    expect(exercise.sessions, hasLength(2));
    expect(exercise.status, ProgressionStatus.progressing);
    expect(exercise.latest!.strength, closeTo(100 * (1 + 6 / 30), 0.001));
    expect(exercise.previous!.strength, closeTo(100 * (1 + 5 / 30), 0.001));
    expect(exercise.latest!.volume, closeTo(100 * 4 * 0.9, 0.001));
    expect(overview.workingSetsThisWeek, 2);
  });

  test('statistics overview uses bodyweight and assisted weight', () async {
    await stats.ensureTemplate(
      name: 'Pull-Up',
      muscleGroup: 'Back',
      exerciseType: ExerciseType.bodyweight,
    );
    await stats.ensureTemplate(
      name: 'Assisted Dip',
      muscleGroup: 'Triceps',
      exerciseType: ExerciseType.assisted,
    );

    await repository.saveWorkout(
      Workout(
        name: 'Bodyweight day',
        date: DateTime.now(),
        bodyweight: 80,
        exercises: [
          Exercise(
            name: 'Pull-Up',
            exerciseType: ExerciseType.bodyweight,
            sets: [WorkoutSet(weight: 0, reps: 8, rir: 2)],
          ),
          Exercise(
            name: 'Assisted Dip',
            exerciseType: ExerciseType.assisted,
            sets: [WorkoutSet(weight: 20, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    final overview = await stats.statisticsOverview();
    final pullUp = overview.exercises.firstWhere(
      (exercise) => exercise.name == 'Pull-Up',
    );
    final assistedDip = overview.exercises.firstWhere(
      (exercise) => exercise.name == 'Assisted Dip',
    );

    expect(pullUp.latest!.strength, closeTo(80 * (1 + 10 / 30), 0.001));
    expect(assistedDip.latest!.strength, closeTo(60 * (1 + 10 / 30), 0.001));
  });

  test('statistics overview marks falling performance', () async {
    await stats.ensureTemplate(name: 'Bench Press', muscleGroup: 'Chest');
    final now = DateTime.now();
    await repository.saveWorkout(
      Workout(
        name: 'Session 1',
        date: now.subtract(const Duration(minutes: 10)),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 1)],
          ),
        ],
      ),
    );
    await repository.saveWorkout(
      Workout(
        name: 'Session 2',
        date: now,
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 4, rir: 0)],
          ),
        ],
      ),
    );

    final overview = await stats.statisticsOverview();
    expect(overview.exercises.single.status, ProgressionStatus.falling);
  });

  test('personal records keep the best set for each exercise', () async {
    await repository.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [
              WorkoutSet(weight: 100, reps: 2, rir: 1),
              WorkoutSet(weight: 60, reps: 8, rir: 2),
            ],
          ),
        ],
      ),
    );
    await repository.saveWorkout(
      Workout(
        name: 'Push day again',
        date: DateTime(2026, 11, 22),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 90, reps: 8, rir: 3)],
          ),
        ],
      ),
    );

    final records = await stats.personalRecords();

    expect(records, hasLength(1));
    final record = records.single;
    expect(record.exerciseName, 'Bench Press');
    expect(record.bestWeight.weight, 100);
    expect(record.bestEstimatedOneRm.weight, 90);
    expect(record.bestEstimatedOneRm.reps, 8);
    expect(record.bestVolume.volume, 90 * 8);
    expect(record.bestReps.reps, 8);
    expect(record.setCount, 3);
  });

  test('personal records only include tracked exercises', () async {
    await repository.saveWorkout(
      Workout(
        name: 'Full body',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Barbell Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
          ),
          Exercise(
            name: 'Barbell Curl',
            sets: [WorkoutSet(weight: 30, reps: 10, rir: 1)],
          ),
        ],
      ),
    );

    // The curated defaults include the bench press but not the curl.
    expect(
      (await stats.personalRecords()).map((record) => record.exerciseName),
      ['Barbell Bench Press'],
    );

    await stats.saveTrackedPrExercises({'barbell curl'});
    expect(
      (await stats.personalRecords()).map((record) => record.exerciseName),
      ['Barbell Curl'],
    );

    await stats.saveTrackedPrExercises(const <String>{});
    expect(await stats.personalRecords(), isEmpty);
  });

  test(
    'tracked exercises fall back to saved exercises without defaults',
    () async {
      await stats.ensureTemplate(name: 'My Lift', muscleGroup: 'Custom');

      expect(await stats.trackedPrExercises(), {'my lift'});
    },
  );

  test('bodyweight sets use bodyweight for volume and PRs', () async {
    await stats.ensureTemplate(
      name: 'Pull-Up',
      muscleGroup: 'Back',
      exerciseType: ExerciseType.bodyweight,
    );

    final workout = Workout(
      name: 'Pull day',
      date: DateTime(2026, 11, 20),
      bodyweight: 80,
      exercises: [
        Exercise(
          name: 'Pull-Up',
          exerciseType: ExerciseType.bodyweight,
          sets: [WorkoutSet(weight: 0, reps: 10, rir: 2)],
        ),
      ],
    );
    await repository.saveWorkout(workout);

    expect(workout.totalVolume, 800);

    final record = (await stats.personalRecords()).single;
    expect(record.bestWeight.weight, 80);
    expect(record.bestWeight.reps, 10);
    expect(record.bestVolume.volume, 800);
    expect(record.setCount, 1);
  });

  test('empty planned sets do not count in the weekly overview', () async {
    final workout = Workout(
      name: 'Push day',
      date: DateTime.now(),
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
    await repository.saveWorkout(workout);

    final overview = await stats.statisticsOverview();

    expect(overview.workingSetsThisWeek, 1);
    expect(overview.volumeThisWeek, 450);
  });

  test('manual PR entries are stored and surfaced on auto records', () async {
    await repository.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 2, rir: 1)],
          ),
        ],
      ),
    );
    final template = (await stats.savedExercises()).single;

    final manual = await stats.addManualPr(
      templateId: template.id,
      repCount: 1,
      weight: 120,
    );

    final record = (await stats.personalRecords()).single;
    expect(record.bestEstimatedOneRm.estimatedOneRm, closeTo(106.666, 0.01));
    expect(record.manualPr?.id, manual.id);
    expect(record.manualPr?.weight, 120);

    await stats.deleteManualPr(manual.id);

    expect(await stats.manualPrs(template.id), isEmpty);
    expect((await stats.personalRecords()).single.manualPr, isNull);
  });

  test(
    'deleting a custom template hides it but keeps logged history',
    () async {
      await stats.ensureTemplate(name: 'My Lift', muscleGroup: 'Custom');
      final created = (await stats.savedExercises()).single;

      await repository.saveWorkout(
        Workout(
          name: 'Push day',
          date: DateTime.now(),
          exercises: [
            Exercise(
              name: 'My Lift',
              sets: [WorkoutSet(weight: 40, reps: 10, rir: 2)],
            ),
          ],
        ),
      );

      await stats.deleteTemplate(created.id);

      expect(await stats.savedExercises(), isEmpty);
      expect(await stats.exerciseHistory(created.id), hasLength(1));
    },
  );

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

  test('weekly goals default to three workouts', () async {
    final goals = await settings.loadGoals();

    expect(goals.workouts, 3);
  });

  test('weekly goals persist selected workout target', () async {
    await settings.saveGoals(const WeeklyGoals(workouts: 5));

    final saved = await settings.loadGoals();
    expect(saved.workouts, 5);

    await settings.saveGoals(const WeeklyGoals(workouts: 2));

    final updated = await settings.loadGoals();
    expect(updated.workouts, 2);
  });

  test('invalid stored goals fall back to defaults', () async {
    await database
        .into(database.appSettings)
        .insert(
          db.AppSettingsCompanion.insert(
            key: 'weekly_workouts_goal:local',
            value: 'not a number',
          ),
        );

    final goals = await settings.loadGoals();

    expect(goals.workouts, 3);
  });

  test('theme mode defaults to system and persists selection', () async {
    expect(await settings.loadThemeMode(), ThemeMode.system);

    await settings.saveThemeMode(ThemeMode.dark);
    expect(await settings.loadThemeMode(), ThemeMode.dark);

    await settings.saveThemeMode(ThemeMode.light);
    expect(await settings.loadThemeMode(), ThemeMode.light);

    await settings.saveThemeMode(ThemeMode.system);
    expect(await settings.loadThemeMode(), ThemeMode.system);
  });

  test('invalid stored theme mode falls back to system', () async {
    await database
        .into(database.appSettings)
        .insert(
          db.AppSettingsCompanion.insert(key: 'theme_mode', value: 'neon'),
        );

    expect(await settings.loadThemeMode(), ThemeMode.system);
  });

  test('routines persist exercises with planned set counts', () async {
    await routines.saveRoutine(
      Routine(
        name: 'Push day',
        exercises: [
          RoutineExercise(name: 'Bench Press', setCount: 3),
          RoutineExercise(name: 'Dips', setCount: 2),
        ],
      ),
    );

    final loaded = await routines.loadRoutines();

    expect(loaded, hasLength(1));
    expect(loaded.single.name, 'Push day');
    expect(loaded.single.exercises.map((e) => e.name).toList(), [
      'Bench Press',
      'Dips',
    ]);
    expect(loaded.single.exercises.map((e) => e.setCount).toList(), [3, 2]);
  });

  test('updating a routine replaces its exercise list', () async {
    await routines.saveRoutine(
      Routine(
        name: 'Legs',
        exercises: [RoutineExercise(name: 'Squat', setCount: 3)],
      ),
    );
    final original = (await routines.loadRoutines()).single;

    await routines.saveRoutine(
      Routine(
        id: original.id,
        name: 'Legs A',
        createdAt: original.createdAt,
        exercises: [RoutineExercise(name: 'Leg Press', setCount: 2)],
      ),
    );

    final updated = (await routines.loadRoutines()).single;
    expect(updated.name, 'Legs A');
    expect(updated.exercises.single.name, 'Leg Press');
    expect(updated.exercises.single.setCount, 2);
  });

  test('deleting a routine hides it from the list', () async {
    final routine = Routine(
      name: 'Pull day',
      exercises: [RoutineExercise(name: 'Pull-Up')],
    );
    await routines.saveRoutine(routine);

    await routines.deleteRoutine(routine.id);

    expect(await routines.loadRoutines(), isEmpty);
  });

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

  test('upgrading a v7 database gives routines private visibility', () async {
    final upgraded = db.AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('''
            CREATE TABLE workouts (
              id TEXT NOT NULL PRIMARY KEY
            )
          ''');
          raw.execute('''
            CREATE TABLE exercise_templates (
              id TEXT NOT NULL PRIMARY KEY
            )
          ''');
          raw.execute('''
            CREATE TABLE routines (
              id TEXT NOT NULL PRIMARY KEY,
              owner_id TEXT NOT NULL DEFAULT 'local',
              name TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              deleted_at INTEGER NULL
            )
          ''');
          raw.execute('''
            INSERT INTO routines
              (id, owner_id, name, created_at, updated_at, deleted_at)
            VALUES ('old-routine', 'local', 'Old routine', 1, 1, NULL)
          ''');
          raw.execute('PRAGMA user_version = 7');
        },
      ),
    );
    addTearDown(upgraded.close);

    final rows = await upgraded.select(upgraded.routines).get();
    expect(rows, hasLength(1));
    expect(rows.single.name, 'Old routine');
    expect(rows.single.visibility, 'private');
  });

  test('deleted exercise templates can be restored by name', () async {
    await stats.ensureTemplate(name: 'My Lift', muscleGroup: 'Custom');
    final original = (await stats.savedExercises()).single;

    await stats.deleteTemplate(original.id);
    expect(await stats.savedExercises(), isEmpty);

    await stats.ensureTemplate(name: 'my lift', muscleGroup: 'Custom');

    final restored = (await stats.savedExercises()).single;
    expect(restored.id, original.id);
    expect(restored.name, 'My Lift');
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

  test('last sync timestamp persists', () async {
    expect(await settings.loadLastSyncAt(), isNull);

    final syncedAt = DateTime(2026, 12, 1, 10, 30);
    await settings.saveLastSyncAt(syncedAt);

    expect(await settings.loadLastSyncAt(), syncedAt.toUtc());
  });

  group('local account scoping', () {
    late LocalAccountScope scope;
    late DriftWorkoutRepository scopedWorkouts;
    late DriftStatisticsRepository scopedStats;
    late DriftSettingsRepository scopedSettings;
    late DriftRoutineRepository scopedRoutines;
    late LocalProfileRepository scopedProfile;

    setUp(() {
      scope = LocalAccountScope(database: database);
      scopedWorkouts = DriftWorkoutRepository(database, account: scope);
      scopedStats = DriftStatisticsRepository(database, account: scope);
      scopedSettings = DriftSettingsRepository(database, account: scope);
      scopedRoutines = DriftRoutineRepository(database, account: scope);
      scopedProfile = LocalProfileRepository(database, account: scope);
    });

    test('first account claims local data and later accounts do not', () async {
      final workout = sampleWorkout();
      await scopedWorkouts.saveWorkout(workout);

      await scope.switchTo('user-a');
      expect(await scopedWorkouts.loadHistory(), hasLength(1));

      await scope.switchTo('user-b');
      expect(await scopedWorkouts.loadHistory(), isEmpty);
      expect(await scopedWorkouts.loadCompletedForSync(), isEmpty);

      await scope.switchTo('user-a');
      expect((await scopedWorkouts.loadHistory()).single.id, workout.id);
    });

    test(
      'signing out hides account data and claims new local data later',
      () async {
        await scope.switchTo('user-a');
        final accountWorkout = sampleWorkout();
        await scopedWorkouts.saveWorkout(accountWorkout);

        await scope.switchTo(null);
        expect(await scopedWorkouts.loadHistory(), isEmpty);

        final localWorkout = sampleWorkout();
        await scopedWorkouts.saveWorkout(localWorkout);

        await scope.switchTo('user-b');
        expect((await scopedWorkouts.loadHistory()).single.id, localWorkout.id);

        await scope.switchTo('user-a');
        expect(
          (await scopedWorkouts.loadHistory()).single.id,
          accountWorkout.id,
        );
      },
    );

    test(
      'statistics only count workouts owned by the current account',
      () async {
        await scopedWorkouts.saveWorkout(
          Workout(
            name: 'Today',
            date: DateTime.now(),
            exercises: [
              Exercise(
                name: 'Bench Press',
                sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
              ),
            ],
          ),
        );

        await scope.switchTo('user-a');
        expect(await scopedStats.workoutsThisWeek(), 1);
        expect(await scopedStats.savedExercises(), hasLength(1));
        expect((await scopedStats.personalRecords()), hasLength(1));

        await scope.switchTo('user-b');
        expect(await scopedStats.workoutsThisWeek(), 0);
        expect(await scopedStats.savedExercises(), isEmpty);
        expect(await scopedStats.personalRecords(), isEmpty);
      },
    );

    test('profile, goals, routines and sync time follow the account', () async {
      await scopedProfile.save(const UserProfile(displayName: 'Local lifter'));
      await scopedSettings.saveGoals(const WeeklyGoals(workouts: 5));
      await scopedSettings.saveLastSyncAt(DateTime(2026, 12, 1, 10));
      await scopedRoutines.saveRoutine(
        Routine(
          name: 'Local push',
          exercises: [RoutineExercise(name: 'Bench Press')],
        ),
      );

      await scope.switchTo('user-a');
      expect((await scopedProfile.load()).displayName, 'Local lifter');
      expect((await scopedSettings.loadGoals()).workouts, 5);
      expect(await scopedSettings.loadLastSyncAt(), isNotNull);
      expect((await scopedRoutines.loadRoutines()).single.name, 'Local push');

      await scopedProfile.save(const UserProfile(displayName: 'Alice'));
      await scopedSettings.saveGoals(const WeeklyGoals(workouts: 2));
      await scope.switchTo('user-b');

      expect((await scopedProfile.load()).displayName, isEmpty);
      expect((await scopedSettings.loadGoals()).workouts, 3);
      expect(await scopedSettings.loadLastSyncAt(), isNull);
      expect(await scopedRoutines.loadRoutines(), isEmpty);

      await scope.switchTo('user-a');
      expect((await scopedProfile.load()).displayName, 'Alice');
      expect((await scopedSettings.loadGoals()).workouts, 2);
    });

    test('templates and manual PRs follow the account', () async {
      await scopedStats.ensureTemplate(
        name: 'Bench Press',
        muscleGroup: 'Chest',
      );
      final template = (await scopedStats.savedExercises()).single;
      await scopedStats.addManualPr(
        templateId: template.id,
        repCount: 1,
        weight: 100,
      );

      await scope.switchTo('user-a');
      expect(await scopedStats.loadTemplatesForSync(), hasLength(1));
      expect(await scopedStats.loadManualPrsForSync(), hasLength(1));

      await scope.switchTo('user-b');
      expect(await scopedStats.loadTemplatesForSync(), isEmpty);
      expect(await scopedStats.loadManualPrsForSync(), isEmpty);
    });
  });
}
