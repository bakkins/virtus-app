import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftWorkoutRepository repository;
  late DriftStatisticsRepository stats;
  setUp(() {
    repos = TestRepos();
    repository = repos.workouts;
    stats = repos.statistics;
  });
  tearDown(() => repos.close());

  Workout sampleWorkout() => repos.sampleWorkout();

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
}
