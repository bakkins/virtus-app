import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/main.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/models/app_notification.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/notification_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/screens/history_grouping.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import 'package:virtus_app/widgets/today_plan_card.dart';
import 'fakes/fake_activity_repository.dart';
import 'fakes/fake_auth_repository.dart';
import 'fakes/fake_friends_repository.dart';
import 'fakes/fake_image_picker_service.dart';
import 'fakes/fake_notification_repository.dart';
import 'fakes/fake_profile_content_repository.dart';
import 'fakes/fake_profile_repository.dart';
import 'fakes/fake_sync_repository.dart';

Future<void> finishWorkout(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('finish-workout-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('finish-workout-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  Future<db.AppDatabase> pumpApp(
    WidgetTester tester, {
    AuthRepository? authRepository,
    SyncRepository? syncRepository,
    ProfileRepository? profileRepository,
    FriendsRepository? friendsRepository,
    ProfileContentRepository? profileContentRepository,
    ActivityRepository? activityRepository,
    NotificationRepository? notificationRepository,
    ImagePickerService? imagePicker,
    db.AppDatabase? existingDatabase,
    LocalAccountScope? accountScope,
    bool enableOnboarding = false,
  }) async {
    final database =
        existingDatabase ?? db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database, account: accountScope),
        statisticsRepository: DriftStatisticsRepository(
          database,
          account: accountScope,
        ),
        settingsRepository: DriftSettingsRepository(
          database,
          account: accountScope,
        ),
        routineRepository: DriftRoutineRepository(
          database,
          account: accountScope,
        ),
        authRepository: authRepository ?? const UnconfiguredAuthRepository(),
        syncRepository: syncRepository ?? const NoopSyncRepository(),
        profileRepository: profileRepository ?? const NoopProfileRepository(),
        friendsRepository: friendsRepository ?? const NoopFriendsRepository(),
        profileContentRepository:
            profileContentRepository ?? const NoopProfileContentRepository(),
        activityRepository:
            activityRepository ?? const NoopActivityRepository(),
        notificationRepository:
            notificationRepository ?? const NoopNotificationRepository(),
        imagePicker: imagePicker ?? const NoopImagePickerService(),
        accountScope: accountScope,
        enableOnboarding: enableOnboarding,
      ),
    );
    await tester.pumpAndSettle();
    return database;
  }

  Future<void> openSection(WidgetTester tester, String section) async {
    await tester.tap(find.byKey(Key('section-$section')));
    await tester.pumpAndSettle();
  }

  Future<void> openAccountSection(WidgetTester tester) async {
    await openSection(tester, 'settings');
    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openActivitySection(WidgetTester tester) async {
    await openAccountSection(tester);
    final button = find.byKey(
      const Key('settings-activity-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Brightness appBrightness(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold))).brightness;

  testWidgets('home screen smoke test', (tester) async {
    await pumpApp(tester);

    expect(find.text('Workout'), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
    expect(find.text('Weekly goals'), findsOneWidget);
    expect(find.text('Tap + to add your first exercise'), findsOneWidget);
    expect(find.text('Completed workouts'), findsOneWidget);
    expect(find.text('0 / 3'), findsOneWidget);
  });

  testWidgets('workout name can be edited', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('rename-workout-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('workout-name-field')),
      'Push day',
    );
    await tester.tap(find.byKey(const Key('workout-name-save')));
    await tester.pumpAndSettle();

    expect(find.text('Push day'), findsOneWidget);
  });

  testWidgets('first run onboarding saves goals and bodyweight', (
    tester,
  ) async {
    final database = await pumpApp(tester, enableOnboarding: true);

    expect(find.byKey(const Key('onboarding-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-get-started')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('onboarding-goal-field')), '4');
    await tester.enterText(
      find.byKey(const Key('onboarding-bodyweight-field')),
      '82.5',
    );
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding-screen')), findsNothing);
    final settings = DriftSettingsRepository(database);
    expect((await settings.loadGoals()).workouts, 4);
    expect(await settings.loadBodyweight(), 82.5);
    expect(await settings.isOnboardingComplete(), isTrue);
  });

  testWidgets('bottom navigation switches sections', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('bottom-navigation-bar')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-statistics')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Statistics'), findsOneWidget);
    expect(
      find.text('Complete a workout to start tracking progression.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(find.text('Local SQLite database'), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-home')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Workout'), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
  });

  testWidgets('app bar keeps workout actions on home only', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('history-button')), findsOneWidget);
    expect(find.byKey(const Key('finish-workout-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('history-button')), findsNothing);
    expect(find.byKey(const Key('finish-workout-button')), findsNothing);
  });

  testWidgets('exercise library picker adds an exercise without typing', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('exercise-search-field')), findsOneWidget);
    expect(find.byKey(const Key('muscle-chip-Chest')), findsOneWidget);
    expect(find.byKey(const Key('muscle-header-Chest')), findsOneWidget);

    await tester.tap(find.byKey(const Key('muscle-chip-Back')));
    await tester.pumpAndSettle();

    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    expect(pullUp, findsOneWidget);
    expect(
      find.byKey(const Key('library-exercise-Barbell Bench Press')),
      findsNothing,
    );

    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
    expect(find.text('1 set'), findsOneWidget);
  });

  testWidgets('custom exercise can still be created', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercise-search-field')),
      'My Lift',
    );
    await tester.pumpAndSettle();
    final createButton = find.byKey(const Key('create-custom-exercise'));
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    await tester.pumpAndSettle();
    expect(find.text('Create exercise'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-exercise-save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('My Lift'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('custom exercises can be deleted from the picker', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('exercise-search-field')),
      'My Lift',
    );
    await tester.pumpAndSettle();
    final createButton = find.byKey(const Key('create-custom-exercise'));
    await tester.ensureVisible(createButton);
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    await tester.pumpAndSettle();
    expect(find.text('Create exercise'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-exercise-save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    final deleteButton = find.byKey(const Key('delete-custom-My Lift'));
    expect(deleteButton, findsOneWidget);
    await tester.ensureVisible(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(find.text('Delete exercise?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(deleteButton, findsNothing);
    expect(find.byKey(const Key('muscle-header-Custom')), findsNothing);
  });

  testWidgets('weekly goals can be edited in settings', (tester) async {
    await pumpApp(tester);

    await openSection(tester, 'settings');
    await tester.enterText(find.byKey(const Key('workouts-goal-field')), '5');

    final saveButton = find.byKey(const Key('save-goals-button'));
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Weekly goals saved'), findsOneWidget);

    await openSection(tester, 'home');

    expect(find.text('0 / 5'), findsOneWidget);
    expect(find.text('Volume'), findsNothing);

    await openSection(tester, 'statistics');

    expect(find.text('Weekly goals'), findsOneWidget);
    expect(find.text('0 / 5'), findsOneWidget);
  });

  testWidgets('routine can be built with planned sets and started', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final routineRepository = DriftRoutineRepository(database);

    await tester.tap(find.byKey(const Key('routines-button')));
    await tester.pumpAndSettle();
    expect(find.text('No routines yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-routine-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name-field')),
      'Push day',
    );

    await tester.tap(find.byKey(const Key('routine-visibility-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-routine-exercise-button')));
    await tester.pumpAndSettle();

    final bench = find.byKey(const Key('library-exercise-Barbell Bench Press'));
    await tester.ensureVisible(bench);
    await tester.pumpAndSettle();
    await tester.tap(bench);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('routine-exercise-Barbell Bench Press')),
      findsOneWidget,
    );

    final plus = find.byKey(const Key('set-count-plus-Barbell Bench Press'));
    await tester.ensureVisible(plus);
    await tester.pumpAndSettle();
    await tester.tap(plus);
    await tester.pumpAndSettle();

    expect(find.text('2 sets'), findsOneWidget);

    final save = find.byKey(const Key('save-routine-button'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    // Saving closes the editor and returns to the routines list instead of
    // leaving the Routines screen entirely.
    expect(find.widgetWithText(AppBar, 'Routines'), findsOneWidget);
    expect(find.byKey(const ValueKey('routine-Push day')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Workout'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-Push day')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Barbell Bench Press'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 sets'), findsOneWidget);
    expect(find.byKey(const Key('save-as-routine-button')), findsNothing);
    expect(find.text('From routine: Push day'), findsOneWidget);

    final addSet = find.text('Add set');
    await tester.ensureVisible(addSet);
    await tester.pumpAndSettle();
    await tester.tap(addSet);
    await tester.pumpAndSettle();

    expect(find.text('3 sets'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reps-0-0')), '8');
    await tester.pumpAndSettle();

    final savedRoutine = (await routineRepository.loadRoutines()).single;
    expect(savedRoutine.name, 'Push day');
    expect(savedRoutine.visibility, ContentVisibility.friends);
    expect(savedRoutine.exercises.single.name, 'Barbell Bench Press');
    expect(savedRoutine.exercises.single.setCount, 2);

    await finishWorkout(tester);

    expect(find.byKey(const Key('save-as-routine-button')), findsOneWidget);
    expect(find.byKey(const Key('routine-source-label')), findsNothing);
  });

  testWidgets('current workout can be saved as a routine', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-as-routine-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('routine-name-field')),
      'My routine',
    );
    await tester.tap(find.byKey(const Key('save-as-routine-confirm')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved as routine'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-routine-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-routine-My routine')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('completed workout populates statistics overview', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    final pullUp = find.byKey(const Key('library-exercise-Pull-Up'));
    await tester.ensureVisible(pullUp);
    await tester.pumpAndSettle();
    await tester.tap(pullUp);
    await tester.pumpAndSettle();

    final weight = find.byKey(const Key('weight-0-0'));
    await tester.ensureVisible(weight);
    await tester.pumpAndSettle();
    await tester.enterText(weight, '50');
    final reps = find.byKey(const Key('reps-0-0'));
    await tester.ensureVisible(reps);
    await tester.pumpAndSettle();
    await tester.enterText(reps, '5');
    await tester.pumpAndSettle();

    await finishWorkout(tester);
    expect(find.text('Bodyweight'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bodyweight-field')), '80');
    await tester.tap(find.byKey(const Key('bodyweight-save')));
    await tester.pumpAndSettle();

    await openSection(tester, 'statistics');

    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Working sets'), findsOneWidget);
    expect(find.text('Progression health'), findsOneWidget);
    expect(find.text('1 New'), findsOneWidget);
    expect(find.text('Muscle groups'), findsOneWidget);
    expect(find.byKey(const Key('muscle-group-Back')), findsOneWidget);

    final backGroup = find.byKey(const Key('muscle-group-Back'));
    await tester.ensureVisible(backGroup);
    await tester.pumpAndSettle();
    await tester.tap(backGroup);
    await tester.pumpAndSettle();

    expect(find.text('Pull-Up'), findsWidgets);
    expect(find.text('New'), findsWidgets);
    expect(find.textContaining('1 sessions'), findsOneWidget);

    await tester.tap(find.text('Pull-Up').first);
    await tester.pumpAndSettle();

    expect(find.text('3M'), findsOneWidget);
    expect(find.byKey(const Key('metric-switcher')), findsOneWidget);
    expect(find.byKey(const Key('exercise-progress-status')), findsOneWidget);
    expect(find.byKey(const Key('exercise-progress-bar-0')), findsOneWidget);
  });

  testWidgets('statistics opens personal records and logs a manual PR', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final repository = DriftWorkoutRepository(database);
    await repository.saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 100, reps: 5, rir: 2)],
          ),
        ],
      ),
    );

    await openSection(tester, 'statistics');
    final recordsCard = find.byKey(const Key('statistics-records-card'));
    await tester.ensureVisible(recordsCard);
    await tester.pumpAndSettle();
    await tester.tap(recordsCard);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Personal records'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('1 set logged'), findsOneWidget);

    await tester.tap(find.text('Log manual PR'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('manual-pr-weight')), '120');
    await tester.tap(find.byKey(const Key('manual-pr-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Manual 1RM'), findsOneWidget);
  });

  testWidgets('last-time hints prefill an exercise', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Push day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Barbell Bench Press',
            sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();

    final bench = find.byKey(const Key('library-exercise-Barbell Bench Press'));
    await tester.ensureVisible(bench);
    await tester.pumpAndSettle();
    await tester.tap(bench);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('last-hint-0-0')), findsOneWidget);
    expect(find.textContaining('Last: 60 kg × 8 @ RIR 2'), findsOneWidget);

    final useLast = find.byKey(const Key('use-last-time-0'));
    await tester.ensureVisible(useLast);
    await tester.pumpAndSettle();
    await tester.tap(useLast);
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('weight-0-0')))
          .initialValue,
      '60',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('reps-0-0')))
          .initialValue,
      '8',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('rir-0-0')))
          .initialValue,
      '2',
    );
  });

  testWidgets('repeat last button restores the last workout', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await DriftWorkoutRepository(database).saveWorkout(
      Workout(
        name: 'Pull day',
        date: DateTime(2026, 11, 20),
        exercises: [
          Exercise(
            name: 'Pull-Up',
            sets: [
              WorkoutSet(weight: 50, reps: 5, rir: 1),
              WorkoutSet(weight: 45, reps: 7, rir: 2),
            ],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tap + to add your first exercise'), findsOneWidget);

    await tester.tap(find.byKey(const Key('repeat-last-workout-button')));
    await tester.pumpAndSettle();

    expect(find.text('Repeated last workout'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TodayPlanCard),
        matching: find.text('Pull-Up'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 sets'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('weight-0-1')))
          .initialValue,
      '45',
    );
  });

  testWidgets('repeat last reports when there is no history', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('repeat-last-workout-button')));
    await tester.pumpAndSettle();

    expect(find.text('No completed workouts yet'), findsOneWidget);
    expect(find.text('Tap + to add your first exercise'), findsOneWidget);
  });

  testWidgets('history groups older workouts by week and month', (
    tester,
  ) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final repository = DriftWorkoutRepository(database);
    final now = DateTime.now();
    final twoWeeksAgo = now.subtract(const Duration(days: 14));
    final twoMonthsAgo = DateTime(now.year, now.month - 2, 15, 12);

    for (final entry in {
      'Today session': now,
      'Two weeks ago': twoWeeksAgo,
      'Two months ago': twoMonthsAgo,
    }.entries) {
      await repository.saveWorkout(
        Workout(name: entry.key, date: entry.value, exercises: []),
      );
    }

    await tester.pumpWidget(
      MainApp(
        repository: repository,
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('history-button')));
    await tester.pumpAndSettle();

    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Past weeks'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
    expect(find.text('Today session'), findsOneWidget);
    expect(find.text('Two weeks ago'), findsNothing);

    String dateKey(DateTime date) => '${date.year}-${date.month}-${date.day}';

    final week = startOfWeek(twoWeeksAgo);
    final weekTile = find.byKey(ValueKey('history-week-${dateKey(week)}'));
    await tester.ensureVisible(weekTile);
    await tester.pumpAndSettle();
    await tester.tap(weekTile);
    await tester.pumpAndSettle();

    expect(find.text('Two weeks ago'), findsOneWidget);
    expect(find.text('Two months ago'), findsNothing);

    final monthTile = find.byKey(
      ValueKey('history-month-${twoMonthsAgo.year}-${twoMonthsAgo.month}'),
    );
    await tester.ensureVisible(monthTile);
    await tester.pumpAndSettle();
    await tester.tap(monthTile);
    await tester.pumpAndSettle();

    final monthWeek = startOfWeek(twoMonthsAgo);
    final monthWeekTile = find.byKey(
      ValueKey('history-week-${dateKey(monthWeek)}'),
    );
    await tester.ensureVisible(monthWeekTile);
    await tester.pumpAndSettle();
    expect(monthWeekTile, findsOneWidget);

    await tester.tap(monthWeekTile);
    await tester.pumpAndSettle();

    expect(find.text('Two months ago'), findsOneWidget);
  });

  testWidgets('history workout sharing can be changed', (tester) async {
    final database = await pumpApp(tester);
    final repository = DriftWorkoutRepository(database);
    final workout = Workout(
      name: 'Shared session',
      date: DateTime.now(),
      exercises: [
        Exercise(
          name: 'Bench Press',
          sets: [WorkoutSet(weight: 80, reps: 5, rir: 2)],
        ),
      ],
    );
    await repository.saveWorkout(workout);

    await tester.tap(find.byKey(const Key('history-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shared session'));
    await tester.pumpAndSettle();

    expect(find.text('Shared with: Private · details visible'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workout-sharing-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-visibility')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Everyone').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-details')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workout-sharing-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Sharing updated'), findsOneWidget);
    expect(find.text('Shared with: Everyone · summary only'), findsOneWidget);

    final saved = (await repository.loadHistory()).single;
    expect(saved.visibility, ContentVisibility.everyone);
    expect(saved.showDetails, isFalse);
  });

  testWidgets('theme mode toggle switches appearance and persists selection', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final settings = DriftSettingsRepository(database);

    expect(appBrightness(tester), Brightness.light);

    await openSection(tester, 'settings');
    expect(find.byKey(const Key('theme-mode-selector')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('theme-mode-dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-dark')));
    await tester.pumpAndSettle();

    expect(appBrightness(tester), Brightness.dark);
    expect(await settings.loadThemeMode(), ThemeMode.dark);
    expect(
      tester
          .widget<RadioGroup<ThemeMode>>(
            find.byKey(const Key('theme-mode-selector')),
          )
          .groupValue,
      ThemeMode.dark,
    );

    await tester.ensureVisible(find.byKey(const Key('theme-mode-light')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-light')));
    await tester.pumpAndSettle();

    expect(appBrightness(tester), Brightness.light);
    expect(await settings.loadThemeMode(), ThemeMode.light);

    await tester.ensureVisible(find.byKey(const Key('theme-mode-system')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-system')));
    await tester.pumpAndSettle();

    expect(await settings.loadThemeMode(), ThemeMode.system);
    expect(appBrightness(tester), Brightness.light);
  });

  testWidgets('persisted theme mode is applied on startup', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final settings = DriftSettingsRepository(database);
    await settings.saveThemeMode(ThemeMode.dark);

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: settings,
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    expect(appBrightness(tester), Brightness.dark);

    await openSection(tester, 'settings');
    expect(
      tester
          .widget<RadioGroup<ThemeMode>>(
            find.byKey(const Key('theme-mode-selector')),
          )
          .groupValue,
      ThemeMode.dark,
    );
  });

  testWidgets('account shows sign in form when configured', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    expect(find.byKey(const Key('account-email-field')), findsOneWidget);
    expect(find.byKey(const Key('account-password-field')), findsOneWidget);
    expect(find.byKey(const Key('account-sign-in-button')), findsOneWidget);
    expect(find.byKey(const Key('account-sign-up-button')), findsOneWidget);
  });

  testWidgets('account sign in and sign out update the section', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password-field')),
      'password',
    );
    await tester.pumpAndSettle();

    final signInButton = find.byKey(const Key('account-sign-in-button'));
    await tester.ensureVisible(signInButton);
    await tester.pumpAndSettle();
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    final currentEmail = find.byKey(
      const Key('account-current-email'),
      skipOffstage: false,
    );
    expect(currentEmail, findsOneWidget);
    expect(find.text('test@example.com', skipOffstage: false), findsOneWidget);
    expect(
      find.byKey(const Key('account-email-field'), skipOffstage: false),
      findsNothing,
    );

    final signOut = find.byKey(
      const Key('account-sign-out-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(signOut);
    await tester.pumpAndSettle();
    await tester.tap(signOut);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-email-field')), findsOneWidget);
    expect(
      find.byKey(const Key('account-current-email'), skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('account sign up shows the signed in state', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'new@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password-field')),
      'password',
    );
    await tester.enterText(
      find.byKey(const Key('account-confirm-password-field')),
      'password',
    );
    final terms = find.byKey(
      const Key('account-terms-checkbox'),
      skipOffstage: false,
    );
    await tester.ensureVisible(terms);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: terms, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();

    final signUpButton = find.byKey(
      const Key('account-sign-up-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(signUpButton);
    await tester.pumpAndSettle();
    await tester.tap(signUpButton);
    await tester.pumpAndSettle();

    // A new account goes straight to profile setup.
    expect(find.byKey(const Key('profile-form')), findsOneWidget);
    expect(find.byKey(const Key('profile-name-field')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('new@example.com', skipOffstage: false), findsOneWidget);
    expect(
      find.byKey(const Key('account-sign-out-button'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('forgot password requests a reset email', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'lifter@example.com',
    );
    final forgot = find.byKey(
      const Key('account-forgot-password'),
      skipOffstage: false,
    );
    await tester.ensureVisible(forgot);
    await tester.pumpAndSettle();
    await tester.tap(forgot);
    await tester.pumpAndSettle();

    expect(auth.resetPasswordCalls, 1);
    expect(auth.lastResetEmail, 'lifter@example.com');
    expect(find.textContaining('Password reset email sent'), findsOneWidget);
  });

  testWidgets('delete account requires confirmation and calls auth', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'lifter@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openSection(tester, 'settings');
    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();

    final deleteAccount = find.byKey(
      const Key('settings-delete-account-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(deleteAccount);
    await tester.pumpAndSettle();
    await tester.tap(deleteAccount);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-account-confirm')));
    await tester.pumpAndSettle();

    expect(auth.deleteAccountCalls, 1);
    expect(find.text('Account deleted'), findsOneWidget);
  });

  testWidgets('switching accounts keeps local workouts isolated', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final database = db.AppDatabase(NativeDatabase.memory());
    final scope = LocalAccountScope(database: database);
    final workouts = DriftWorkoutRepository(database, account: scope);

    await workouts.saveWorkout(
      Workout(
        name: 'Local push',
        date: DateTime.now(),
        exercises: [
          Exercise(
            name: 'Bench Press',
            sets: [WorkoutSet(weight: 60, reps: 8, rir: 2)],
          ),
        ],
      ),
    );

    await pumpApp(
      tester,
      authRepository: auth,
      existingDatabase: database,
      accountScope: scope,
    );

    auth.emitUser(const AuthUser(id: 'user-a', email: 'a@example.com'));
    await tester.pumpAndSettle();
    expect(scope.ownerId, 'user-a');
    expect((await workouts.loadHistory()).single.name, 'Local push');

    auth.emitUser(const AuthUser(id: 'user-b', email: 'b@example.com'));
    await tester.pumpAndSettle();
    expect(scope.ownerId, 'user-b');
    expect(await workouts.loadHistory(), isEmpty);
    expect(await workouts.loadCompletedForSync(), isEmpty);

    auth.emitUser(null);
    await tester.pumpAndSettle();
    expect(scope.ownerId, 'local');
    expect(await workouts.loadHistory(), isEmpty);
  });

  testWidgets('account displays auth errors', (tester) async {
    final auth = FakeAuthRepository(
      signInError: const AuthFailure('Invalid email or password.'),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password-field')),
      'wrong-password',
    );
    await tester.pumpAndSettle();

    final signInButton = find.byKey(const Key('account-sign-in-button'));
    await tester.ensureVisible(signInButton);
    await tester.pumpAndSettle();
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('account-auth-error'), skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.text('Invalid email or password.', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byKey(const Key('account-email-field')), findsOneWidget);
  });

  testWidgets('account reports unconfigured online features', (tester) async {
    await pumpApp(tester);
    await openAccountSection(tester);

    expect(find.byKey(const Key('account-unconfigured')), findsOneWidget);
    expect(find.byKey(const Key('account-email-field')), findsNothing);
  });

  testWidgets('account shows existing signed in user on startup', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'saved@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    expect(find.text('saved@example.com'), findsOneWidget);
    expect(find.byKey(const Key('account-sign-out-button')), findsOneWidget);
  });

  testWidgets('sync section prompts sign in when signed out', (tester) async {
    await pumpApp(tester);
    await openAccountSection(tester);

    expect(find.byKey(const Key('sync-section')), findsOneWidget);
    expect(
      find.text(
        'Sign in to sync workouts, routines and exercises',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('sync-now-button'), skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('sync runs on sign in and shows the result', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final sync = FakeSyncRepository();
    await pumpApp(tester, authRepository: auth, syncRepository: sync);
    await openAccountSection(tester);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'test@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password-field')),
      'password',
    );
    await tester.pumpAndSettle();

    final signInButton = find.byKey(const Key('account-sign-in-button'));
    await tester.ensureVisible(signInButton);
    await tester.pumpAndSettle();
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(sync.callCount, 1);
    expect(
      find.text('Sync complete · 1 pushed · 2 pulled', skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('sync-now-button'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('sync now button triggers a manual sync', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'saved@example.com'),
    );
    addTearDown(auth.dispose);
    final sync = FakeSyncRepository();
    await pumpApp(tester, authRepository: auth, syncRepository: sync);
    await openAccountSection(tester);

    await tester.pumpAndSettle();
    expect(sync.callCount, 1);

    final syncButton = find.byKey(
      const Key('sync-now-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(syncButton);
    await tester.pumpAndSettle();
    await tester.tap(syncButton);
    await tester.pumpAndSettle();

    expect(sync.callCount, 2);
    expect(
      find.text('Sync complete · 1 pushed · 2 pulled', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('sync displays friendly errors', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'saved@example.com'),
    );
    addTearDown(auth.dispose);
    final sync = FakeSyncRepository(
      error: Exception('Failed host lookup: supabase'),
    );
    await pumpApp(tester, authRepository: auth, syncRepository: sync);
    await openAccountSection(tester);

    expect(
      find.text(
        'Cannot reach the server. Check your connection and Supabase config.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('settings opens the friends screen', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    await openAccountSection(tester);

    final friendsButton = find.byKey(
      const Key('settings-friends-button'),
      skipOffstage: false,
    );
    await tester.ensureVisible(friendsButton);
    await tester.pumpAndSettle();
    await tester.tap(friendsButton);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Friends'), findsOneWidget);
    expect(find.byKey(const Key('friend-search-field')), findsOneWidget);
  });

  testWidgets('profile button opens the profile screen', (tester) async {
    final profile = FakeProfileRepository();
    await pumpApp(tester, profileRepository: profile);

    final button = find.byKey(const Key('profile-button'));
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-form')), findsOneWidget);
    expect(find.byKey(const Key('profile-name-field')), findsOneWidget);
    expect(find.byKey(const Key('profile-bio-field')), findsOneWidget);
    expect(find.byKey(const Key('profile-save-button')), findsOneWidget);
  });

  testWidgets('signed-out profile asks for sign in and can go back', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signed-out-profile-dialog')), findsOneWidget);
    expect(find.text('Sign in required'), findsOneWidget);

    await tester.tap(find.byKey(const Key('signed-out-profile-back')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signed-out-profile-dialog')), findsNothing);
    expect(find.byKey(const Key('profile-form')), findsNothing);
  });

  testWidgets('signed-out profile can open the sign in screen', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signed-out-profile-sign-in')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-in-screen')), findsOneWidget);
    expect(find.byKey(const Key('account-email-field')), findsOneWidget);
    expect(find.byKey(const Key('profile-form')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('account-email-field')),
      'returning@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('account-password-field')),
      'password',
    );
    await tester.pumpAndSettle();
    final signInButton = find.byKey(const Key('account-sign-in-button'));
    await tester.ensureVisible(signInButton);
    await tester.pumpAndSettle();
    await tester.tap(signInButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sign-in-screen')), findsNothing);
    expect(find.byKey(const Key('profile-button')), findsOneWidget);
  });

  testWidgets('profile screen shows saved values', (tester) async {
    final profile = FakeProfileRepository(
      profile: UserProfile(displayName: 'John Doe', bio: 'Powerlifter'),
    );
    await pumpApp(tester, profileRepository: profile);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('profile-name-field')))
          .controller
          ?.text,
      'John Doe',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('profile-bio-field')))
          .controller
          ?.text,
      'Powerlifter',
    );
    expect(find.text('JD', skipOffstage: false), findsNWidgets(2));
  });

  testWidgets('profile save stores name and bio then returns home', (
    tester,
  ) async {
    final profile = FakeProfileRepository();
    await pumpApp(tester, profileRepository: profile);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('profile-name-field')),
      'Jane Roe',
    );
    await tester.enterText(
      find.byKey(const Key('profile-bio-field')),
      'Runs and lifts',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile-save-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-form')), findsNothing);
    expect(profile.saveCount, 1);
    expect(profile.lastSaved?.displayName, 'Jane Roe');
    expect(profile.lastSaved?.bio, 'Runs and lifts');
  });

  testWidgets('profile avatar upload uses picked image when signed in', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'profile@example.com'),
    );
    addTearDown(auth.dispose);
    final profile = FakeProfileRepository();
    final picker = FakeImagePickerService(
      picked: PickedImage(
        bytes: Uint8List.fromList([1, 2, 3]),
        extension: 'png',
      ),
    );
    await pumpApp(
      tester,
      authRepository: auth,
      profileRepository: profile,
      imagePicker: picker,
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    final pickButton = find.byKey(const Key('profile-pick-avatar-button'));
    await tester.ensureVisible(pickButton);
    await tester.pumpAndSettle();
    await tester.tap(pickButton);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('profile-name-field')),
      'Avatar User',
    );
    await tester.tap(find.byKey(const Key('profile-save-button')));
    await tester.pumpAndSettle();

    expect(profile.lastSaved?.avatarUrl, 'https://example.com/avatar.jpg');
    expect(profile.lastSaved?.displayName, 'Avatar User');
  });

  testWidgets('profile shows local-only message when signed out', (
    tester,
  ) async {
    final profile = FakeProfileRepository();
    await pumpApp(tester, profileRepository: profile);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to claim a username'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('profile-username-field')))
          .enabled,
      isFalse,
    );

    await tester.drag(
      find.byKey(const Key('profile-form')),
      const Offset(0, -700),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Profile is saved on this device only', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('profile saves username and sharing visibility when signed in', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'profile@example.com'),
    );
    addTearDown(auth.dispose);
    final profile = FakeProfileRepository();
    final friends = FakeFriendsRepository();
    await pumpApp(
      tester,
      authRepository: auth,
      profileRepository: profile,
      friendsRepository: friends,
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('profile-username-field')),
      'Lauris_99',
    );
    await tester.pumpAndSettle();

    final prsPicker = find.byKey(const Key('profile-prs-visibility'));
    await tester.ensureVisible(prsPicker);
    await tester.pumpAndSettle();
    await tester.tap(prsPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Friends').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile-save-button')));
    await tester.pumpAndSettle();

    expect(profile.lastSaved?.username, 'Lauris_99');
    expect(profile.lastSaved?.prsVisibility, ContentVisibility.friends);
    expect(profile.lastSaved?.workoutsVisibility, ContentVisibility.private);
  });

  testWidgets('profile rejects an invalid username', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'profile@example.com'),
    );
    addTearDown(auth.dispose);
    final profile = FakeProfileRepository();
    await pumpApp(tester, authRepository: auth, profileRepository: profile);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('profile-username-field')),
      '1bad',
    );
    await tester.tap(find.byKey(const Key('profile-save-button')));
    await tester.pumpAndSettle();

    expect(profile.saveCount, 0);
    expect(find.textContaining('3-20 letters'), findsWidgets);
  });

  testWidgets('profile friends button opens the friends screen', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'profile@example.com'),
    );
    addTearDown(auth.dispose);
    await pumpApp(
      tester,
      authRepository: auth,
      profileRepository: FakeProfileRepository(),
      friendsRepository: FakeFriendsRepository(),
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Friends'), findsOneWidget);
    expect(find.byKey(const Key('friend-search-field')), findsOneWidget);
    expect(find.text('No friends yet'), findsOneWidget);
  });

  testWidgets('friends screen accepts an incoming request', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      requests: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.pending,
          incoming: true,
          friendshipId: 'friendship-1',
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    expect(find.text('@jane'), findsOneWidget);
    await tester.tap(find.byKey(const Key('friend-accept-friendship-1')));
    await tester.pumpAndSettle();

    expect(friends.acceptCount, 1);
    expect(friends.lastActionId, 'friendship-1');
  });

  testWidgets('friends screen searches and sends a request', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      searchResults: const [
        FriendUser(id: 'user-2', displayName: 'Jane Roe', username: 'jane'),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('friend-search-field')),
      'jane',
    );
    await tester.tap(find.byKey(const Key('friend-search-button')));
    await tester.pumpAndSettle();

    expect(friends.lastQuery, 'jane');
    expect(find.text('@jane'), findsOneWidget);

    await tester.tap(find.byKey(const Key('friend-add-user-2')));
    await tester.pumpAndSettle();

    expect(friends.sendCount, 1);
    expect(friends.lastSentUserId, 'user-2');
  });

  testWidgets('friends screen removes a friend', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      friends: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.accepted,
          friendshipId: 'friendship-2',
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, friendsRepository: friends);

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('friend-remove-friendship-2')));
    await tester.pumpAndSettle();

    expect(friends.removeCount, 1);
    expect(find.text('No friends yet'), findsOneWidget);
  });

  testWidgets('friend profile shows shared records and workout summary', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      friends: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.accepted,
          friendshipId: 'friendship-2',
        ),
      ],
    );
    final content = FakeProfileContentRepository(
      member: MemberProfile(
        id: 'user-2',
        displayName: 'Jane Roe',
        username: 'jane',
        avatarUrl: null,
        bio: 'Powerlifter',
        personalRecords: const [
          MemberPersonalRecord(
            exerciseName: 'Bench Press',
            setCount: 8,
            bestWeight: 100,
            bestWeightReps: 3,
            bestE1rm: 112.5,
            bestE1rmWeight: 100,
            bestE1rmReps: 3,
            bestVolume: 800,
            bestVolumeWeight: 80,
            bestVolumeReps: 10,
            bestReps: 12,
            bestRepsWeight: 60,
          ),
        ],
        recentWorkouts: [
          MemberWorkoutSummary(
            id: 'workout-1',
            name: 'Push day',
            date: DateTime(2026, 11, 20),
            exerciseCount: 1,
            setCount: 3,
            totalVolume: 1200,
            visibility: ContentVisibility.friends,
            showDetails: false,
          ),
        ],
        routines: const [],
      ),
    );

    await pumpApp(
      tester,
      authRepository: auth,
      friendsRepository: friends,
      profileContentRepository: content,
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('@jane').first);
    await tester.pumpAndSettle();

    expect(content.lastUserId, 'user-2');
    expect(find.text('Personal records'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.textContaining('Best e1RM 112.5 kg'), findsOneWidget);
    expect(find.byKey(const Key('member-profile-list')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('member-profile-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();

    expect(find.text('Push day'), findsOneWidget);
  });

  testWidgets('friend profile shows shared routines and copies one', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      friends: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.accepted,
          friendshipId: 'friendship-2',
        ),
      ],
    );
    final content = FakeProfileContentRepository(
      member: MemberProfile(
        id: 'user-2',
        displayName: 'Jane Roe',
        username: 'jane',
        avatarUrl: null,
        bio: '',
        personalRecords: const [],
        recentWorkouts: const [],
        routines: [
          MemberRoutine(
            id: 'routine-1',
            name: 'Jane Push',
            updatedAt: DateTime(2026, 12, 4),
            exercises: const [
              MemberRoutineExercise(name: 'Bench Press', setCount: 3),
              MemberRoutineExercise(name: 'Dips', setCount: 2),
            ],
          ),
        ],
      ),
    );

    final database = await pumpApp(
      tester,
      authRepository: auth,
      friendsRepository: friends,
      profileContentRepository: content,
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('@jane').first);
    await tester.pumpAndSettle();

    final routineTile = find.byKey(const ValueKey('member-routine-routine-1'));
    await tester.ensureVisible(routineTile);
    await tester.pumpAndSettle();
    await tester.tap(routineTile);
    await tester.pumpAndSettle();

    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('3 sets'), findsOneWidget);

    final copyButton = find.byKey(const ValueKey('copy-routine-routine-1'));
    await tester.ensureVisible(copyButton);
    await tester.pumpAndSettle();
    await tester.tap(copyButton);
    await tester.pumpAndSettle();

    expect(find.text('Copied "Jane Push"'), findsOneWidget);

    final copied = await database.select(database.routines).get();
    expect(copied, hasLength(1));
    expect(copied.single.name, 'Jane Push');
    expect(copied.single.visibility, 'private');

    final copiedExercises = await database
        .select(database.routineExercises)
        .get();
    expect(copiedExercises.map((e) => e.name).toList(), [
      'Bench Press',
      'Dips',
    ]);
    expect(copiedExercises.map((e) => e.setCount).toList(), [3, 2]);
  });

  testWidgets('friend profile respects per-workout detail sharing', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'friends@example.com'),
    );
    addTearDown(auth.dispose);
    final friends = FakeFriendsRepository(
      friends: const [
        FriendUser(
          id: 'user-2',
          displayName: 'Jane Roe',
          username: 'jane',
          status: FriendshipStatus.accepted,
          friendshipId: 'friendship-2',
        ),
      ],
    );
    final detail = Workout(
      id: 'workout-2',
      name: 'Open day',
      date: DateTime(2026, 11, 19),
      exercises: [
        Exercise(
          name: 'Squat',
          sets: [WorkoutSet(weight: 120, reps: 3, rir: 1)],
        ),
      ],
    );
    final content = FakeProfileContentRepository(
      member: MemberProfile(
        id: 'user-2',
        displayName: 'Jane Roe',
        username: 'jane',
        avatarUrl: null,
        bio: '',
        personalRecords: const [],
        recentWorkouts: [
          MemberWorkoutSummary(
            id: 'workout-1',
            name: 'Hidden day',
            date: DateTime(2026, 11, 20),
            exerciseCount: 1,
            setCount: 1,
            totalVolume: 100,
            visibility: ContentVisibility.friends,
            showDetails: false,
          ),
          MemberWorkoutSummary(
            id: 'workout-2',
            name: 'Open day',
            date: DateTime(2026, 11, 19),
            exerciseCount: 1,
            setCount: 1,
            totalVolume: 360,
            visibility: ContentVisibility.friends,
            showDetails: true,
          ),
        ],
        routines: const [],
      ),
      detail: detail,
    );

    await pumpApp(
      tester,
      authRepository: auth,
      friendsRepository: friends,
      profileContentRepository: content,
    );

    await tester.tap(find.byKey(const Key('profile-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-friends-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('@jane').first);
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('member-profile-list')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hidden day'));
    await tester.pumpAndSettle();

    expect(find.text("This workout's details are private"), findsOneWidget);
    expect(content.loadDetailCount, 0);

    await tester.tap(find.text('Open day'));
    await tester.pumpAndSettle();

    expect(content.loadDetailCount, 1);
    expect(content.lastWorkoutId, 'workout-2');
    expect(find.text('Squat'), findsOneWidget);
    expect(find.textContaining('120 kg × 3 reps'), findsOneWidget);
  });

  testWidgets('settings opens the friend activity feed', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'feed@example.com'),
    );
    addTearDown(auth.dispose);
    final activity = FakeActivityRepository(
      workouts: [
        ActivityWorkout(
          id: 'workout-1',
          actor: const FriendUser(
            id: 'user-2',
            displayName: 'Jane Roe',
            username: 'jane',
          ),
          name: 'Push day',
          date: DateTime(2026, 11, 20),
          exerciseCount: 3,
          setCount: 9,
          totalVolume: 1800,
          showDetails: true,
          likeCount: 2,
          likedByMe: false,
        ),
      ],
      records: [
        ActivityRecord(
          actor: const FriendUser(
            id: 'user-2',
            displayName: 'Jane Roe',
            username: 'jane',
          ),
          exerciseName: 'Bench Press',
          bestWeight: 100,
          bestWeightReps: 3,
          bestE1rm: 112.5,
          bestE1rmWeight: 100,
          bestE1rmReps: 3,
          updatedAt: DateTime(2026, 11, 21),
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, activityRepository: activity);
    await openActivitySection(tester);

    expect(find.widgetWithText(AppBar, 'Activity'), findsOneWidget);
    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('Bench Press PR'), findsOneWidget);
    expect(find.textContaining('3 exercises · 9 sets'), findsOneWidget);
    expect(activity.loadCount, 1);
  });

  testWidgets('activity feed likes and unlikes a workout', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'feed@example.com'),
    );
    addTearDown(auth.dispose);
    final activity = FakeActivityRepository(
      workouts: [
        ActivityWorkout(
          id: 'workout-1',
          actor: const FriendUser(
            id: 'user-2',
            displayName: 'Jane Roe',
            username: 'jane',
          ),
          name: 'Push day',
          date: DateTime(2026, 11, 20),
          exerciseCount: 3,
          setCount: 9,
          totalVolume: 1800,
          showDetails: true,
          likeCount: 2,
          likedByMe: false,
        ),
      ],
    );
    await pumpApp(tester, authRepository: auth, activityRepository: activity);
    await openActivitySection(tester);

    final likeButton = find.byKey(const Key('activity-like-workout-1'));
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);

    await tester.tap(likeButton);
    await tester.pumpAndSettle();

    expect(activity.setLikeCount, 1);
    expect(activity.lastLikedWorkoutId, 'workout-1');
    expect(activity.lastLikedValue, true);
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(likeButton);
    await tester.pumpAndSettle();

    expect(activity.setLikeCount, 2);
    expect(activity.lastLikedValue, false);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
  });

  testWidgets('activity feed opens comments and posts one', (tester) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'feed@example.com'),
    );
    addTearDown(auth.dispose);
    final activity = FakeActivityRepository(
      workouts: [
        ActivityWorkout(
          id: 'workout-1',
          actor: const FriendUser(
            id: 'user-2',
            displayName: 'Jane Roe',
            username: 'jane',
          ),
          name: 'Push day',
          date: DateTime(2026, 11, 20),
          exerciseCount: 3,
          setCount: 9,
          totalVolume: 1800,
          showDetails: true,
          likeCount: 2,
          likedByMe: false,
          commentCount: 1,
        ),
      ],
      comments: {
        'workout-1': [
          WorkoutComment(
            id: 'comment-1',
            workoutId: 'workout-1',
            author: const FriendUser(
              id: 'user-2',
              displayName: 'Jane Roe',
              username: 'jane',
            ),
            body: 'Strong work!',
            createdAt: DateTime(2026, 11, 20, 10),
            isMine: false,
          ),
        ],
      },
    );
    await pumpApp(tester, authRepository: auth, activityRepository: activity);
    await openActivitySection(tester);

    await tester.tap(find.byKey(const Key('activity-comments-workout-1')));
    await tester.pumpAndSettle();

    expect(activity.loadCommentsCount, 1);
    expect(activity.lastLoadedCommentsWorkoutId, 'workout-1');
    expect(find.text('Strong work!'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('comment-input')),
      'Nice session',
    );
    await tester.tap(find.byKey(const Key('comment-send')));
    await tester.pumpAndSettle();

    expect(activity.addCommentCount, 1);
    expect(activity.lastCommentWorkoutId, 'workout-1');
    expect(activity.lastCommentBody, 'Nice session');
    expect(find.text('Nice session'), findsOneWidget);

    await tester.tap(find.byKey(const Key('comment-delete-comment-new-1')));
    await tester.pumpAndSettle();

    expect(activity.deleteCommentCount, 1);
    expect(activity.lastDeletedCommentId, 'comment-new-1');
    expect(find.text('Nice session'), findsNothing);
    expect(activity.commentsFor('workout-1'), hasLength(1));
  });

  testWidgets('activity feed asks signed out users to sign in', (tester) async {
    await pumpApp(tester);
    await openActivitySection(tester);

    expect(find.text('Sign in to see friend activity.'), findsOneWidget);
  });

  testWidgets('app bar shows unread notifications and marks all read', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'notifications@example.com'),
    );
    addTearDown(auth.dispose);
    final notifications = FakeNotificationRepository(
      notifications: [
        AppNotification(
          id: 'notification-1',
          type: AppNotificationType.friendRequest,
          actor: const FriendUser(
            id: 'user-2',
            displayName: 'Jane Roe',
            username: 'jane',
          ),
          title: 'Friend request',
          body: 'Jane Roe sent you a friend request',
          createdAt: DateTime(2026, 12, 5, 10),
          friendshipId: 'friendship-1',
        ),
        AppNotification(
          id: 'notification-2',
          type: AppNotificationType.workoutLike,
          actor: const FriendUser(id: 'user-2', displayName: 'Jane Roe'),
          title: 'New like',
          body: 'Jane Roe liked Push day',
          createdAt: DateTime(2026, 12, 4, 10),
          readAt: DateTime(2026, 12, 4, 12),
          workoutId: 'workout-1',
        ),
      ],
    );
    addTearDown(notifications.dispose);

    await pumpApp(
      tester,
      authRepository: auth,
      notificationRepository: notifications,
    );

    expect(find.byKey(const Key('notifications-button')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('notifications-badge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('notifications-button')));
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Jane Roe sent you a friend request'), findsOneWidget);

    await tester.tap(find.byKey(const Key('mark-all-read-button')));
    await tester.pumpAndSettle();

    expect(notifications.markAllReadCount, 1);
    expect(find.byKey(const Key('mark-all-read-button')), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('notifications-badge')),
        matching: find.text('1'),
      ),
      findsNothing,
    );
  });

  testWidgets('tapping a notification opens its workout and marks it read', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'notifications@example.com'),
    );
    addTearDown(auth.dispose);
    final content = FakeProfileContentRepository(
      detail: Workout(
        id: 'workout-1',
        name: 'Push day',
        date: DateTime(2026, 12, 4),
        exercises: [
          Exercise(
            id: 'exercise-1',
            name: 'Bench Press',
            sets: [WorkoutSet(id: 'set-1', weight: 100, reps: 5, rir: 2)],
          ),
        ],
      ),
    );
    final notifications = FakeNotificationRepository(
      notifications: [
        AppNotification(
          id: 'notification-1',
          type: AppNotificationType.workoutComment,
          actor: const FriendUser(id: 'user-2', displayName: 'Jane Roe'),
          title: 'New comment',
          body: 'Jane Roe commented on Push day: "Strong session"',
          createdAt: DateTime(2026, 12, 5, 10),
          workoutId: 'workout-1',
          commentId: 'comment-1',
        ),
      ],
    );
    addTearDown(notifications.dispose);

    await pumpApp(
      tester,
      authRepository: auth,
      notificationRepository: notifications,
      profileContentRepository: content,
    );

    await tester.tap(find.byKey(const Key('notifications-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-item-notification-1')));
    await tester.pumpAndSettle();

    expect(notifications.markReadCount, 1);
    expect(notifications.lastReadNotificationId, 'notification-1');
    expect(content.loadDetailCount, 1);
    expect(content.lastWorkoutId, 'workout-1');
    expect(find.text('Bench Press'), findsOneWidget);
  });

  testWidgets('notification badge updates when realtime reports a change', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      user: const AuthUser(id: 'user-1', email: 'notifications@example.com'),
    );
    addTearDown(auth.dispose);
    final notifications = FakeNotificationRepository();
    addTearDown(notifications.dispose);

    await pumpApp(
      tester,
      authRepository: auth,
      notificationRepository: notifications,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('notifications-badge')),
        matching: find.text('1'),
      ),
      findsNothing,
    );

    notifications.addNotification(
      AppNotification(
        id: 'notification-1',
        type: AppNotificationType.friendAccepted,
        actor: const FriendUser(id: 'user-2', displayName: 'Jane Roe'),
        title: 'Friend request accepted',
        body: 'Jane Roe accepted your friend request',
        createdAt: DateTime(2026, 12, 5, 10),
        friendshipId: 'friendship-1',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('notifications-badge')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });
}
