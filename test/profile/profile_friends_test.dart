import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/models/user_profile.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/services/image_picker_service.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_friends_repository.dart';
import '../support/fakes/fake_image_picker_service.dart';
import '../support/fakes/fake_profile_content_repository.dart';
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
    expect(find.text('Best set'), findsOneWidget);
    expect(find.text('100 kg'), findsOneWidget);
    expect(find.text('3 reps'), findsOneWidget);
    expect(find.text('Best e1RM'), findsNothing);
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
}
