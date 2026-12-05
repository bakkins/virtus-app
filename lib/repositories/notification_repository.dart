import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/models/app_notification.dart';
import 'package:virtus_app/models/friendship.dart';

class NotificationFailure implements Exception {
  const NotificationFailure(this.message);

  final String message;

  @override
  String toString() => 'NotificationFailure: $message';
}

abstract class NotificationRepository {
  bool get isAvailable;

  Future<List<AppNotification>> loadNotifications({int limit = 50});

  Future<int> loadUnreadCount();

  Future<void> markRead(String notificationId);

  Future<void> markAllRead();

  /// Emits whenever the signed-in user's notification rows change.
  Stream<void> watchChanges();
}

class NoopNotificationRepository implements NotificationRepository {
  const NoopNotificationRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<List<AppNotification>> loadNotifications({int limit = 50}) async =>
      const [];

  @override
  Future<int> loadUnreadCount() async => 0;

  @override
  Future<void> markRead(String notificationId) {
    throw const NotificationFailure('Sign in to manage notifications.');
  }

  @override
  Future<void> markAllRead() {
    throw const NotificationFailure('Sign in to manage notifications.');
  }

  @override
  Stream<void> watchChanges() => const Stream<void>.empty();
}

class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<List<AppNotification>> loadNotifications({int limit = 50}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const NotificationFailure('Sign in to see notifications.');
    }

    final rows = await _client
        .from('notifications')
        .select(
          'id,actor_id,type,title,body,workout_id,comment_id,'
          'friendship_id,read_at,created_at',
        )
        .eq('recipient_id', user.id)
        .order('created_at', ascending: false)
        .limit(limit);

    final notifications = [
      for (final row in rows) Map<String, dynamic>.from(row as Map),
    ];
    final profiles = await _loadProfiles({
      for (final row in notifications)
        if (row['actor_id'] != null) row['actor_id'] as String,
    });

    return [for (final row in notifications) _fromMap(row, profiles)];
  }

  @override
  Future<int> loadUnreadCount() async {
    final user = _client.auth.currentUser;
    if (user == null) return 0;

    return await _client
        .from('notifications')
        .count()
        .eq('recipient_id', user.id)
        .isFilter('read_at', null);
  }

  @override
  Future<void> markRead(String notificationId) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const NotificationFailure('Sign in to manage notifications.');
    }

    await _client.rpc(
      'mark_notification_read',
      params: {'p_notification_id': notificationId},
    );
  }

  @override
  Future<void> markAllRead() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const NotificationFailure('Sign in to manage notifications.');
    }

    await _client.rpc('mark_all_notifications_read');
  }

  @override
  Stream<void> watchChanges() {
    final user = _client.auth.currentUser;
    if (user == null) return const Stream<void>.empty();

    RealtimeChannel? channel;
    late final StreamController<void> controller;
    controller = StreamController<void>.broadcast(
      onListen: () {
        channel = _client.channel(
          'notifications-${user.id}-${DateTime.now().microsecondsSinceEpoch}',
        );
        channel!
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'notifications',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'recipient_id',
                value: user.id,
              ),
              callback: (_) => controller.add(null),
            )
            .subscribe();
      },
      onCancel: () async {
        final active = channel;
        channel = null;
        if (active != null) await _client.removeChannel(active);
      },
    );
    return controller.stream;
  }

  AppNotification _fromMap(
    Map<String, dynamic> row,
    Map<String, FriendUser> profiles,
  ) {
    final actorId = row['actor_id'] as String?;
    return AppNotification(
      id: row['id'] as String,
      type: AppNotificationType.fromValue(row['type']),
      actor: profiles[actorId] ?? FriendUser(id: actorId ?? ''),
      title: row['title'] as String? ?? 'Notification',
      body: row['body'] as String? ?? '',
      createdAt:
          _parseDate(row['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      readAt: _parseDate(row['read_at']),
      workoutId: row['workout_id'] as String?,
      commentId: row['comment_id'] as String?,
      friendshipId: row['friendship_id'] as String?,
    );
  }

  Future<Map<String, FriendUser>> _loadProfiles(Set<String> ids) async {
    if (ids.isEmpty) return const {};

    final rows = await _client
        .from('profiles')
        .select('id,display_name,username,avatar_url')
        .inFilter('id', ids.toList());

    return {
      for (final row in rows)
        (Map<String, dynamic>.from(row as Map)['id'] as String): _profileToUser(
          Map<String, dynamic>.from(row as Map),
        ),
    };
  }

  FriendUser _profileToUser(Map<String, dynamic> row) => FriendUser(
    id: row['id'] as String,
    displayName: row['display_name'] as String? ?? '',
    username: row['username'] as String?,
    avatarUrl: row['avatar_url'] as String?,
  );
}

DateTime? _parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String notificationErrorMessage(Object error) {
  if (error is NotificationFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('permission denied') ||
      message.contains('row-level security')) {
    return 'You cannot see these notifications.';
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not load notifications. Please try again.';
}
