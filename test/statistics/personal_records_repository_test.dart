import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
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
}
