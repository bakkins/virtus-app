import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/state/workout_controller.dart';

void main() {
  test(
    'finishing a routine workout saves latest sets and clears source',
    () async {
      final database = db.AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkoutRepository(database);
      final controller = WorkoutController(repository: repository);

      controller.startRoutine(
        Routine(
          name: 'Push day',
          exercises: [RoutineExercise(name: 'Bench Press', setCount: 1)],
        ),
      );
      controller.updateSet(0, 0, weight: 50, reps: 5, rir: 1);

      final saved = await controller.finishWorkout();

      expect(saved, isTrue);
      expect(controller.startedFromRoutine, isFalse);

      final history = await repository.loadHistory();
      expect(history, hasLength(1));
      final set = history.single.exercises.single.sets.single;
      expect(set.weight, 50);
      expect(set.reps, 5);
      expect(set.rir, 1);
    },
  );

  test(
    'last session hints resolve by name and can prefill a workout',
    () async {
      final database = db.AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkoutRepository(database);
      await repository.saveWorkout(
        Workout(
          name: 'Push day',
          date: DateTime(2026, 11, 20),
          exercises: [
            Exercise(
              name: 'Bench Press',
              sets: [
                WorkoutSet(weight: 60, reps: 8, rir: 2),
                WorkoutSet(weight: 55, reps: 10, rir: 3),
              ],
            ),
          ],
        ),
      );

      final controller = WorkoutController(
        repository: repository,
        statisticsRepository: DriftStatisticsRepository(database),
      );
      controller.addExercise('bench press');

      final hint = await controller.lastSessionFor('Bench Press');
      expect(hint, isNotNull);
      expect(hint!.sets, hasLength(2));

      controller.applyLastSession(0, hint);
      final sets = controller.exercises.single.sets;
      expect(sets, hasLength(2));
      expect(sets.first.weight, 60);
      expect(sets.first.reps, 8);
      expect(sets.first.rir, 2);
      expect(sets.last.weight, 55);
      expect(sets.last.reps, 10);

      expect(await controller.finishWorkout(), isTrue);
    },
  );

  test('adding a set can use the next last-session set', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final controller = WorkoutController(repository: repository);

    controller.addExercise('Squat');
    controller.addSet(0, hint: const SetHint(weight: 80, reps: 5, rir: 1));

    final set = controller.exercises.single.sets.last;
    expect(set.weight, 80);
    expect(set.reps, 5);
    expect(set.rir, 1);

    expect(await controller.finishWorkout(), isTrue);
  });

  test('repeating the last workout copies its exercises and sets', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    await repository.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    final controller = WorkoutController(
      repository: repository,
      statisticsRepository: DriftStatisticsRepository(database),
    );

    expect(await controller.repeatLastWorkout(), isTrue);

    final current = controller.workout;
    expect(current.name, 'Push day');
    expect(current.exercises.single.name, 'Bench Press');
    expect(current.exercises.single.sets.single.weight, 60);
    expect(current.exercises.single.sets.single.reps, 8);
    final history = await repository.loadHistory();
    expect(history.single.id, isNot(current.id));

    expect(await controller.finishWorkout(), isTrue);
  });

  test('finishing without a performed set is rejected', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final controller = WorkoutController(repository: repository);

    controller.addExercise('Bench Press');

    expect(controller.hasValidSet, isFalse);
    expect(await controller.finishWorkout(), isFalse);
    expect(await repository.loadHistory(), isEmpty);
  });

  test('finishing prunes planned sets that were not performed', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final controller = WorkoutController(repository: repository);

    controller.addExercise('Bench Press');
    controller.addSet(0);
    controller.updateSet(0, 0, weight: 80, reps: 5, rir: 2);

    expect(await controller.finishWorkout(), isTrue);

    final history = await repository.loadHistory();
    expect(history.single.exercises.single.sets, hasLength(1));
  });

  test('discarding clears the draft and history is unchanged', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final controller = WorkoutController(repository: repository);

    controller.addExercise('Bench Press');
    controller.updateSet(0, 0, weight: 80, reps: 5, rir: 2);
    await controller.discardWorkout();

    expect(controller.exercises, isEmpty);
    expect((await repository.loadCurrent())?.exercises, isEmpty);
    expect(await repository.loadHistory(), isEmpty);
  });

  test('repeating a workout preserves exercise types', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    await DriftStatisticsRepository(database).ensureTemplate(
      name: 'Pull-Up',
      muscleGroup: 'Back',
      exerciseType: ExerciseType.bodyweight,
    );
    await repository.saveWorkout(
      Workout(
        name: 'Pull day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Pull-Up',
            exerciseType: ExerciseType.bodyweight,
            sets: [WorkoutSet(weight: 0, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    final controller = WorkoutController(repository: repository);
    expect(await controller.repeatLastWorkout(), isTrue);
    expect(controller.exercises.single.exerciseType, ExerciseType.bodyweight);
  });

  test('starting a routine preserves planned exercise types', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final controller = WorkoutController(
      repository: DriftWorkoutRepository(database),
    );

    controller.startRoutine(
      Routine(
        name: 'Pull day',
        exercises: [
          RoutineExercise(
            name: 'Pull-Up',
            setCount: 2,
            exerciseType: ExerciseType.bodyweight,
          ),
        ],
      ),
    );

    expect(controller.exercises.single.exerciseType, ExerciseType.bodyweight);
  });

  test('repeating without history leaves the workout empty', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final controller = WorkoutController(
      repository: DriftWorkoutRepository(database),
    );

    expect(await controller.repeatLastWorkout(), isFalse);
    expect(controller.exercises, isEmpty);
  });
}
