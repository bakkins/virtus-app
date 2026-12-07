import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/auth_repository.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/test_app.dart';

void main() {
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
}
