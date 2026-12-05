import 'package:flutter/material.dart';
import 'package:virtus_app/models/app_notification.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/friends_repository.dart';
import 'package:virtus_app/repositories/notification_repository.dart';
import 'package:virtus_app/repositories/profile_content_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/screens/friends_screen.dart';
import 'package:virtus_app/screens/history_detail_screen.dart';
import 'package:virtus_app/screens/member_profile_screen.dart';
import 'package:virtus_app/theme/theme_extensions.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.repository,
    this.profileContentRepository = const NoopProfileContentRepository(),
    this.friendsRepository = const NoopFriendsRepository(),
    this.routineRepository,
  });

  final NotificationRepository repository;
  final ProfileContentRepository profileContentRepository;
  final FriendsRepository friendsRepository;
  final RoutineRepository? routineRepository;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification>? _notifications;
  bool _loading = true;
  bool _markingAll = false;
  String? _message;
  String? _openingWorkoutId;

  int get _unreadCount =>
      _notifications?.where((item) => !item.isRead).length ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.repository.isAvailable) {
      setState(() {
        _notifications = const [];
        _loading = false;
        _message = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final notifications = await widget.repository.loadNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = notificationErrorMessage(error);
      });
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAll || _unreadCount == 0) return;

    final previous = _notifications;
    final now = DateTime.now();
    setState(() {
      _markingAll = true;
      _notifications = [
        for (final item in _notifications ?? const <AppNotification>[])
          item.isRead ? item : item.copyWith(readAt: now),
      ];
    });

    try {
      await widget.repository.markAllRead();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _notifications = previous);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notificationErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _openNotification(AppNotification notification) async {
    if (!notification.isRead) {
      _markLocallyRead(notification.id);
      try {
        await widget.repository.markRead(notification.id);
      } on Object catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(notificationErrorMessage(error))),
        );
      }
    }

    if (!mounted) return;

    switch (notification.type) {
      case AppNotificationType.workoutLike:
      case AppNotificationType.workoutComment:
        await _openWorkout(notification);
      case AppNotificationType.friendRequest:
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FriendsScreen(
              repository: widget.friendsRepository,
              profileContentRepository: widget.profileContentRepository,
              routineRepository: widget.routineRepository,
            ),
          ),
        );
        if (mounted) await _load();
      case AppNotificationType.friendAccepted:
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MemberProfileScreen(
              userId: notification.actor.id,
              repository: widget.profileContentRepository,
              routineRepository: widget.routineRepository,
              fallbackName: notification.actor.displayName,
            ),
          ),
        );
      case AppNotificationType.unknown:
        break;
    }
  }

  void _markLocallyRead(String notificationId) {
    final now = DateTime.now();
    setState(() {
      _notifications = [
        for (final item in _notifications ?? const <AppNotification>[])
          item.id == notificationId && !item.isRead
              ? item.copyWith(readAt: now)
              : item,
      ];
    });
  }

  Future<void> _openWorkout(AppNotification notification) async {
    final workoutId = notification.workoutId;
    if (workoutId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This workout is no longer available.')),
      );
      return;
    }

    setState(() => _openingWorkoutId = notification.id);
    try {
      final workout = await widget.profileContentRepository.loadWorkoutDetail(
        workoutId,
      );
      if (!mounted) return;
      if (workout == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This workout is no longer available.')),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HistoryDetailScreen(workout: workout),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(profileContentErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _openingWorkoutId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.appTokens;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (_unreadCount > 0)
            TextButton(
              key: const Key('mark-all-read-button'),
              onPressed: _markingAll ? null : _markAllRead,
              child: const Text('Mark all read'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                key: const Key('notifications-list'),
                padding: EdgeInsets.symmetric(vertical: tokens.spacing.sm),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (!widget.repository.isAvailable)
                    const _EmptyState(message: 'Sign in to see notifications.')
                  else if (_message != null)
                    _ErrorState(message: _message!, onRetry: _load)
                  else if (_notifications == null || _notifications!.isEmpty)
                    const _EmptyState(
                      message:
                          "You're all caught up. New friend requests, "
                          'likes, and comments will appear here.',
                    )
                  else
                    for (final notification in _notifications!)
                      _NotificationTile(
                        notification: notification,
                        opening: _openingWorkoutId == notification.id,
                        onTap: () => _openNotification(notification),
                      ),
                ],
              ),
            ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.opening,
    required this.onTap,
  });

  final AppNotification notification;
  final bool opening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = !notification.isRead;

    return Material(
      color: unread
          ? scheme.primaryContainer.withValues(alpha: 0.35)
          : Colors.transparent,
      child: InkWell(
        key: ValueKey('notification-item-${notification.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NotificationAvatar(actor: notification.actor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _relativeTime(context, notification.createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notification.body,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (opening) ...[
                const SizedBox(width: 12),
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _relativeTime(BuildContext context, DateTime value) {
    final local = value.toLocal();
    final difference = DateTime.now().difference(local);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m';
    if (difference.inDays < 1) return '${difference.inHours}h';
    if (difference.inDays < 7) return '${difference.inDays}d';
    return MaterialLocalizations.of(context).formatMediumDate(local);
  }
}

class _NotificationAvatar extends StatelessWidget {
  const _NotificationAvatar({required this.actor});

  final FriendUser actor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = Text(
      actor.initials,
      style: TextStyle(
        color: scheme.onPrimaryContainer,
        fontWeight: FontWeight.bold,
      ),
    );

    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.primaryContainer,
      child: actor.avatarUrl == null || actor.avatarUrl!.isEmpty
          ? initials
          : ClipOval(
              child: Image(
                image: NetworkImage(actor.avatarUrl!),
                width: 40,
                height: 40,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials,
              ),
            ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Text(
            message,
            key: const Key('notification-status'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
