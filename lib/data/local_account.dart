import 'package:flutter/foundation.dart';
import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/data/local_owner.dart';

/// Tracks which local account currently owns the SQLite data.
///
/// Local-only data uses [localOwnerId]. When a user signs in for the first
/// time, their local rows are claimed so they are not exposed to the next
/// account that signs in on the same device.
class LocalAccountScope extends ChangeNotifier {
  LocalAccountScope({required this.database}) : _ownerId = localOwnerId;

  final AppDatabase database;

  String _ownerId;
  Future<void>? _pendingSwitch;
  String? _pendingOwner;

  String get ownerId => _ownerId;

  Future<void> switchTo(String? userId) {
    final next = userId ?? localOwnerId;
    if (next == _ownerId) return Future.value();

    final pending = _pendingSwitch;
    if (pending != null) {
      if (_pendingOwner == next) return pending;
      return pending.then((_) => switchTo(next));
    }

    _pendingOwner = next;
    final future = _apply(next).whenComplete(() {
      _pendingSwitch = null;
      _pendingOwner = null;
    });
    _pendingSwitch = future;
    return future;
  }

  Future<void> _apply(String next) async {
    if (next != localOwnerId) {
      await database.claimLocalData(next);
    }
    _ownerId = next;
    notifyListeners();
  }
}
