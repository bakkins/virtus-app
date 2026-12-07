import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftWorkoutRepository repository;
  setUp(() {
    repos = TestRepos();
    repository = repos.workouts;
  });
  tearDown(() => repos.close());

  Workout sampleWorkout() => repos.sampleWorkout();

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
}
