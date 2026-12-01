import 'package:virtus_app/repositories/sync_repository.dart';

class FakeSyncRepository implements SyncRepository {
  FakeSyncRepository({
    this.available = true,
    this.lastSync,
    this.result,
    this.error,
  });

  bool available;
  DateTime? lastSync;
  SyncResult? result;
  Object? error;
  int callCount = 0;

  @override
  bool get isAvailable => available;

  @override
  Future<DateTime?> lastSyncAt() async => lastSync;

  @override
  Future<SyncResult> syncNow() async {
    callCount++;
    if (error != null) throw error!;
    return result ??
        SyncResult(
          pushed: 1,
          pulled: 2,
          syncedAt: DateTime(2026, 12, 1, 10, 30),
        );
  }
}
