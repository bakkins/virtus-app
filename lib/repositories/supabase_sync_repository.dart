import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';

class SupabaseSyncRepository implements SyncRepository {
  SupabaseSyncRepository({
    required this._workouts,
    required this._settings,
    required this._statistics,
    this.account,
    SupabaseClient? client,
  }) : _client = client ?? Supabase.instance.client;

  final WorkoutRepository _workouts;
  final SettingsRepository _settings;
  final StatisticsRepository _statistics;
  final LocalAccountScope? account;
  final SupabaseClient _client;

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<DateTime?> lastSyncAt() => _settings.loadLastSyncAt();

  @override
  Future<SyncResult> syncNow() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const SyncFailure('Sign in to sync workouts.');
    }

    final scope = account;
    if (scope != null) {
      await scope.switchTo(user.id);
      if (scope.ownerId != user.id) {
        throw const SyncFailure('Your account changed. Try syncing again.');
      }
    }

    final localWorkouts = await _workouts.loadCompletedForSync();
    final localById = <String, Workout>{
      for (final workout in localWorkouts) workout.id: workout,
    };

    final rows = await _client.from('workouts').select().eq('user_id', user.id);
    final remoteById = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      remoteById[map['id'] as String] = map;
    }

    var pushed = 0;
    for (final workout in localWorkouts) {
      final remote = remoteById[workout.id];
      if (remote == null || _isLocalNewer(workout.updatedAt, remote)) {
        await _pushWorkout(user.id, workout);
        pushed++;
      }
    }

    var pulled = 0;
    for (final entry in remoteById.entries) {
      final remote = entry.value;
      final local = localById[entry.key];
      if (local != null && !_isRemoteNewer(remote, local.updatedAt)) {
        continue;
      }
      final workout = await _pullWorkout(remote);
      await _workouts.replaceSyncedWorkout(workout);
      pulled++;
    }

    await _syncPersonalRecords(user.id);

    final syncedAt = DateTime.now().toUtc();
    await _settings.saveLastSyncAt(syncedAt);
    return SyncResult(pushed: pushed, pulled: pulled, syncedAt: syncedAt);
  }

  Future<void> _pushWorkout(String userId, Workout workout) async {
    await _client.from('workouts').upsert({
      'id': workout.id,
      'user_id': userId,
      'name': workout.name,
      'date': workout.date.toUtc().toIso8601String(),
      'status': 'completed',
      'visibility': workout.visibility.value,
      'show_details': workout.showDetails,
      'exercise_count': workout.exercises.length,
      'set_count': workout.totalSets,
      'total_volume': workout.totalVolume,
      'created_at': workout.createdAt.toUtc().toIso8601String(),
      'updated_at': workout.updatedAt.toUtc().toIso8601String(),
      'deleted_at': workout.deletedAt?.toUtc().toIso8601String(),
    }, onConflict: 'id');

    if (workout.deletedAt != null) return;

    await _client
        .from('workout_exercises')
        .delete()
        .eq('workout_id', workout.id);

    final exerciseRows = <Map<String, dynamic>>[];
    final setRows = <Map<String, dynamic>>[];

    for (var i = 0; i < workout.exercises.length; i++) {
      final exercise = workout.exercises[i];
      exerciseRows.add({
        'id': exercise.id,
        'user_id': userId,
        'workout_id': workout.id,
        'name': exercise.name,
        'position': i,
      });

      for (var j = 0; j < exercise.sets.length; j++) {
        final set = exercise.sets[j];
        setRows.add({
          'id': set.id,
          'user_id': userId,
          'exercise_id': exercise.id,
          'weight': set.weight,
          'reps': set.reps,
          'rir': set.rir,
          'position': j,
        });
      }
    }

    if (exerciseRows.isNotEmpty) {
      await _client
          .from('workout_exercises')
          .upsert(exerciseRows, onConflict: 'id');
    }
    if (setRows.isNotEmpty) {
      await _client.from('workout_sets').upsert(setRows, onConflict: 'id');
    }
  }

  Future<Workout> _pullWorkout(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final exerciseRows = await _client
        .from('workout_exercises')
        .select()
        .eq('workout_id', id)
        .order('position');

    final exercises = <Exercise>[];
    for (final exerciseRow in exerciseRows) {
      final exercise = Map<String, dynamic>.from(exerciseRow as Map);
      final exerciseId = exercise['id'] as String;
      final name = exercise['name'] as String;
      await _statistics.ensureTemplate(name: name, muscleGroup: '');

      final setRows = await _client
          .from('workout_sets')
          .select()
          .eq('exercise_id', exerciseId)
          .order('position');

      final sets = <WorkoutSet>[
        for (final setRow in setRows)
          WorkoutSet(
            id: (Map<String, dynamic>.from(setRow as Map))['id'] as String?,
            weight: (setRow['weight'] as num).toDouble(),
            reps: (setRow['reps'] as num).toInt(),
            rir: (setRow['rir'] as num).toInt(),
          ),
      ];

      exercises.add(Exercise(id: exerciseId, name: name, sets: sets));
    }

    return Workout(
      id: id,
      name: row['name'] as String,
      date: _parseDate(row['date']) ?? DateTime.now().toUtc(),
      createdAt: _parseDate(row['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now().toUtc(),
      deletedAt: _parseDate(row['deleted_at']),
      visibility: ContentVisibility.fromValue(row['visibility']),
      showDetails: row['show_details'] as bool? ?? true,
      exercises: exercises,
    );
  }

  Future<void> _syncPersonalRecords(String userId) async {
    final records = await _statistics.personalRecords();
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = [
      for (final record in records) _personalRecordRow(userId, record, now),
    ];
    final keep = rows.map((row) => row['normalized_name']).toSet();

    final existing = await _client
        .from('profile_personal_records')
        .select('normalized_name')
        .eq('user_id', userId);
    final stale = existing
        .map(
          (row) =>
              (Map<String, dynamic>.from(row as Map))['normalized_name']
                  as String,
        )
        .where((name) => !keep.contains(name))
        .toList();

    if (stale.isNotEmpty) {
      await _client
          .from('profile_personal_records')
          .delete()
          .eq('user_id', userId)
          .inFilter('normalized_name', stale);
    }
    if (rows.isNotEmpty) {
      await _client
          .from('profile_personal_records')
          .upsert(rows, onConflict: 'user_id,normalized_name');
    }
  }

  Map<String, Object?> _personalRecordRow(
    String userId,
    PersonalRecord record,
    String updatedAt,
  ) => {
    'user_id': userId,
    'normalized_name': record.exerciseName.trim().toLowerCase(),
    'exercise_name': record.exerciseName,
    'set_count': record.setCount,
    'best_weight': record.bestWeight.weight,
    'best_weight_reps': record.bestWeight.reps,
    'best_e1rm': record.bestEstimatedOneRm.estimatedOneRm,
    'best_e1rm_weight': record.bestEstimatedOneRm.weight,
    'best_e1rm_reps': record.bestEstimatedOneRm.reps,
    'best_volume': record.bestVolume.volume,
    'best_volume_weight': record.bestVolume.weight,
    'best_volume_reps': record.bestVolume.reps,
    'best_reps': record.bestReps.reps,
    'best_reps_weight': record.bestReps.weight,
    'updated_at': updatedAt,
  };

  bool _isLocalNewer(DateTime localUpdatedAt, Map<String, dynamic> remote) {
    final remoteUpdatedAt = _parseDate(remote['updated_at']);
    if (remoteUpdatedAt == null) return true;
    return localUpdatedAt.toUtc().isAfter(remoteUpdatedAt.toUtc());
  }

  bool _isRemoteNewer(Map<String, dynamic> remote, DateTime localUpdatedAt) {
    final remoteUpdatedAt = _parseDate(remote['updated_at']);
    if (remoteUpdatedAt == null) return false;
    return remoteUpdatedAt.toUtc().isAfter(localUpdatedAt.toUtc());
  }

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
