class SyncFailure implements Exception {
  const SyncFailure(this.message);

  final String message;

  @override
  String toString() => 'SyncFailure: $message';
}

class SyncResult {
  const SyncResult({
    required this.pushed,
    required this.pulled,
    required this.syncedAt,
  });

  final int pushed;
  final int pulled;
  final DateTime syncedAt;

  String get message => 'Sync complete · $pushed pushed · $pulled pulled';
}

abstract class SyncRepository {
  bool get isAvailable;

  Future<DateTime?> lastSyncAt();

  Future<SyncResult> syncNow();
}

class NoopSyncRepository implements SyncRepository {
  const NoopSyncRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<DateTime?> lastSyncAt() async => null;

  @override
  Future<SyncResult> syncNow() {
    throw const SyncFailure('Sign in to sync your data.');
  }
}

String syncErrorMessage(Object error) {
  if (error is SyncFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not sync your data. Please try again.';
}
