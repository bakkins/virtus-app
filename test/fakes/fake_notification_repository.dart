import 'dart:async';

import 'package:virtus_app/models/app_notification.dart';
import 'package:virtus_app/repositories/notification_repository.dart';

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({
    this.available = true,
    List<AppNotification> notifications = const [],
    this.loadError,
    this.markReadError,
    this.markAllReadError,
  }) : _notifications = [...notifications];

  bool available;
  final List<AppNotification> _notifications;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  Object? loadError;
  Object? markReadError;
  Object? markAllReadError;

  int loadCount = 0;
  int markReadCount = 0;
  int markAllReadCount = 0;
  String? lastReadNotificationId;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  @override
  bool get isAvailable => available;

  @override
  Future<List<AppNotification>> loadNotifications({int limit = 50}) async {
    loadCount++;
    if (loadError != null) throw loadError!;
    return [..._notifications];
  }

  @override
  Future<int> loadUnreadCount() async {
    if (loadError != null) throw loadError!;
    return _notifications.where((item) => !item.isRead).length;
  }

  @override
  Future<void> markRead(String notificationId) async {
    markReadCount++;
    lastReadNotificationId = notificationId;
    if (markReadError != null) throw markReadError!;

    final index = _notifications.indexWhere(
      (item) => item.id == notificationId,
    );
    if (index == -1) return;
    _notifications[index] = _notifications[index].copyWith(
      readAt: DateTime.now(),
    );
    _changes.add(null);
  }

  @override
  Future<void> markAllRead() async {
    markAllReadCount++;
    if (markAllReadError != null) throw markAllReadError!;

    final now = DateTime.now();
    for (var index = 0; index < _notifications.length; index++) {
      final item = _notifications[index];
      if (!item.isRead) {
        _notifications[index] = item.copyWith(readAt: now);
      }
    }
    _changes.add(null);
  }

  @override
  Stream<void> watchChanges() => _changes.stream;

  void addNotification(AppNotification notification) {
    _notifications.insert(0, notification);
    _changes.add(null);
  }

  void emitChange() => _changes.add(null);

  Future<void> dispose() => _changes.close();
}
