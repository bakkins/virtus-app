import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftRoutineRepository routines;
  setUp(() {
    repos = TestRepos();
    routines = repos.routines;
  });
  tearDown(() => repos.close());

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
}
