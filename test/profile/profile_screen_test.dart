import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_friends_repository.dart';
import '../support/fakes/fake_image_picker_service.dart';
import '../support/fakes/fake_profile_repository.dart';
import '../support/test_app.dart';

void main() {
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
}
