import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_friends_repository.dart';
import '../support/fakes/fake_profile_content_repository.dart';
import '../support/test_app.dart';

void main() {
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
