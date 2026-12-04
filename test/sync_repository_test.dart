import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/repositories/sync_repository.dart';

void main() {
  test('noop sync repository stays offline', () async {
    const repository = NoopSyncRepository();

    expect(repository.isAvailable, isFalse);
    expect(await repository.lastSyncAt(), isNull);
    expect(
      () => repository.syncNow(),
      throwsA(
        isA<SyncFailure>().having(
          (error) => error.message,
          'message',
          'Sign in to sync your data.',
        ),
      ),
    );
  });

  test('sync result summarizes pushed and pulled workouts', () {
    final result = SyncResult(
      pushed: 2,
      pulled: 3,
      syncedAt: DateTime(2026, 12, 1),
    );

    expect(result.message, 'Sync complete · 2 pushed · 3 pulled');
    expect(result.pushed, 2);
    expect(result.pulled, 3);
  });

  test('sync errors map to friendly messages', () {
    expect(
      syncErrorMessage(const SyncFailure('Custom sync problem')),
      'Custom sync problem',
    );
    expect(
      syncErrorMessage(Exception('Failed host lookup: supabase')),
      'Cannot reach the server. Check your connection and Supabase config.',
    );
    expect(
      syncErrorMessage(Exception('something else')),
      'Could not sync your data. Please try again.',
    );
  });

  test('workout keeps optional deleted timestamp for tombstones', () {
    final deletedAt = DateTime(2026, 12, 1, 12);
    final workout = Workout(
      name: 'Old workout',
      date: DateTime(2026, 11, 30),
      deletedAt: deletedAt,
      exercises: const [],
    );

    expect(workout.deletedAt, deletedAt);
    expect(Workout.fromJson(workout.toJson()).deletedAt, deletedAt);
  });
}
