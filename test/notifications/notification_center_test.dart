import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/models/app_notification.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import '../support/fakes/fake_auth_repository.dart';
import '../support/fakes/fake_notification_repository.dart';
import '../support/fakes/fake_profile_content_repository.dart';
import '../support/test_app.dart';

void main() {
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
