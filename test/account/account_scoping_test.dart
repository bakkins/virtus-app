import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/data/database.dart' as db;
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late db.AppDatabase database;
  setUp(() {
    repos = TestRepos();
    database = repos.database;
  });
  tearDown(() => repos.close());

  Workout sampleWorkout() => repos.sampleWorkout();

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
