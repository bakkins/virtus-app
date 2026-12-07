import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/main.dart';
import 'package:virtus_app/repositories/activity_repository.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/notification_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/profile_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/services/image_picker_service.dart';

Future<void> finishWorkout(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('finish-workout-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('finish-workout-confirm')));
  await tester.pumpAndSettle();
}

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
  final database = existingDatabase ?? db.AppDatabase(NativeDatabase.memory());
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
      activityRepository: activityRepository ?? const NoopActivityRepository(),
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

/// Scrolls the home page past the header so workout fields are built.
Future<void> revealWorkout(WidgetTester tester) async {
  final scroll = find.byKey(const Key('workout-scroll'));
  if (scroll.evaluate().isEmpty) return;
  await tester.drag(scroll, const Offset(0, -600));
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
