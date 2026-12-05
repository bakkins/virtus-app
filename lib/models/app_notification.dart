import 'package:virtus_app/models/friendship.dart';

enum AppNotificationType {
  workoutLike,
  workoutComment,
  friendRequest,
  friendAccepted,
  unknown;

  String get value => switch (this) {
    AppNotificationType.workoutLike => 'workout_like',
    AppNotificationType.workoutComment => 'workout_comment',
    AppNotificationType.friendRequest => 'friend_request',
    AppNotificationType.friendAccepted => 'friend_accepted',
    AppNotificationType.unknown => 'unknown',
  };

  static AppNotificationType fromValue(Object? value) => switch (value) {
    'workout_like' => AppNotificationType.workoutLike,
    'workout_comment' => AppNotificationType.workoutComment,
    'friend_request' => AppNotificationType.friendRequest,
    'friend_accepted' => AppNotificationType.friendAccepted,
    _ => AppNotificationType.unknown,
  };
}

/// A social event addressed to the signed-in user.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.actor,
    required this.title,
    required this.body,
    required this.createdAt,
    this.readAt,
    this.workoutId,
    this.commentId,
    this.friendshipId,
  });

  final String id;
  final AppNotificationType type;
  final FriendUser actor;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;
  final String? workoutId;
  final String? commentId;
  final String? friendshipId;

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt}) => AppNotification(
    id: id,
    type: type,
    actor: actor,
    title: title,
    body: body,
    createdAt: createdAt,
    readAt: readAt ?? this.readAt,
    workoutId: workoutId,
    commentId: commentId,
    friendshipId: friendshipId,
  );
}
