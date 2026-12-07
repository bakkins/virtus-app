import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_sync_repository.dart';
import '../support/test_app.dart';

void main() {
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
}
