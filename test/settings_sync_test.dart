import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/main.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'fakes/fake_auth_repository.dart';
import 'fakes/fake_sync_repository.dart';
import 'support/pump_app.dart';

void main() {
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
}
