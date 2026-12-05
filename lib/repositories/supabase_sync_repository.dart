import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_template.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/sync_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';

class SupabaseSyncRepository implements SyncRepository {
  SupabaseSyncRepository({
    required this._workouts,
    required this._settings,
    required this._statistics,
    required this._routines,
    this.account,
    SupabaseClient? client,
  }) : _client = client ?? Supabase.instance.client;

  final WorkoutRepository _workouts;
  final SettingsRepository _settings;
  final StatisticsRepository _statistics;
  final RoutineRepository _routines;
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
      throw const SyncFailure('Sign in to sync your data.');
    }

    final scope = account;
    if (scope != null) {
      await scope.switchTo(user.id);
      if (scope.ownerId != user.id) {
        throw const SyncFailure('Your account changed. Try syncing again.');
      }
    }

    final workouts = await _syncWorkouts(user.id);
    final templates = await _syncTemplates(user.id);
    final routines = await _syncRoutines(user.id);
    final manualPrs = await _syncManualPrs(user.id);

    await _syncPersonalRecords(user.id);

    final syncedAt = DateTime.now().toUtc();
    await _settings.saveLastSyncAt(syncedAt);
    return SyncResult(
      pushed:
          workouts.pushed +
          templates.pushed +
          routines.pushed +
          manualPrs.pushed,
      pulled:
          workouts.pulled +
          templates.pulled +
          routines.pulled +
          manualPrs.pulled,
      syncedAt: syncedAt,
    );
  }

  Future<({int pushed, int pulled})> _syncWorkouts(String userId) async {
    final localWorkouts = await _workouts.loadCompletedForSync();
    final localById = <String, Workout>{
      for (final workout in localWorkouts) workout.id: workout,
    };

    final rows = await _client.from('workouts').select().eq('user_id', userId);
    final remoteById = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      remoteById[map['id'] as String] = map;
    }

    var pushed = 0;
    for (final workout in localWorkouts) {
      final remote = remoteById[workout.id];
      if (remote == null || _isLocalNewer(workout.updatedAt, remote)) {
        await _pushWorkout(userId, workout);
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

    return (pushed: pushed, pulled: pulled);
  }

  Future<({int pushed, int pulled})> _syncTemplates(String userId) async {
    final localTemplates = await _statistics.loadTemplatesForSync();
    final localByName = <String, ExerciseTemplate>{
      for (final template in localTemplates) template.normalizedName: template,
    };

    final rows = await _client
        .from('exercise_templates')
        .select()
        .eq('user_id', userId);
    final remoteByName = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      remoteByName[map['normalized_name'] as String] = map;
    }

    var pushed = 0;
    for (final template in localTemplates) {
      final remote = remoteByName[template.normalizedName];
      if (remote == null || _isLocalNewer(template.updatedAt, remote)) {
        await _client
            .from('exercise_templates')
            .upsert(
              _templateRow(userId, template, remote),
              onConflict: 'user_id,normalized_name',
            );
        pushed++;
      }
    }

    var pulled = 0;
    for (final entry in remoteByName.entries) {
      final remote = entry.value;
      final local = localByName[entry.key];
      if (local != null && !_isRemoteNewer(remote, local.updatedAt)) {
        continue;
      }
      await _statistics.replaceSyncedTemplate(_templateFromRow(remote, local));
      pulled++;
    }

    return (pushed: pushed, pulled: pulled);
  }

  Future<({int pushed, int pulled})> _syncRoutines(String userId) async {
    final localRoutines = await _routines.loadRoutinesForSync();
    final localById = <String, Routine>{
      for (final routine in localRoutines) routine.id: routine,
    };

    final rows = await _client.from('routines').select().eq('user_id', userId);
    final remoteById = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      remoteById[map['id'] as String] = map;
    }

    var pushed = 0;
    for (final routine in localRoutines) {
      final remote = remoteById[routine.id];
      if (remote == null || _isLocalNewer(routine.updatedAt, remote)) {
        await _pushRoutine(userId, routine);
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
      final routine = await _pullRoutine(remote);
      await _routines.replaceSyncedRoutine(routine);
      pulled++;
    }

    return (pushed: pushed, pulled: pulled);
  }

  Future<({int pushed, int pulled})> _syncManualPrs(String userId) async {
    final localPrs = await _statistics.loadManualPrsForSync();
    final localById = <String, ManualPrSyncRecord>{
      for (final pr in localPrs) pr.id: pr,
    };

    final rows = await _client
        .from('exercise_prs')
        .select()
        .eq('user_id', userId);
    final remoteById = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      remoteById[map['id'] as String] = map;
    }

    var pushed = 0;
    for (final pr in localPrs) {
      final remote = remoteById[pr.id];
      if (remote == null || _isLocalNewer(pr.updatedAt, remote)) {
        await _client.from('exercise_prs').upsert({
          'id': pr.id,
          'user_id': userId,
          'normalized_name': pr.normalizedName,
          'exercise_name': pr.exerciseName,
          'rep_count': pr.repCount,
          'weight': pr.weight,
          'date': pr.date.toUtc().toIso8601String(),
          'updated_at': pr.updatedAt.toUtc().toIso8601String(),
          'deleted_at': pr.deletedAt?.toUtc().toIso8601String(),
        }, onConflict: 'id');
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
      await _statistics.replaceSyncedManualPr(_manualPrFromRow(remote));
      pulled++;
    }

    return (pushed: pushed, pulled: pulled);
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
      'bodyweight': workout.bodyweight,
      'exercise_count': workout.exercises.length,
      'set_count': workout.performedSets,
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
      await _statistics.ensureTemplate(
        name: name,
        muscleGroup: '',
        restoreDeleted: false,
      );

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
      bodyweight: (row['bodyweight'] as num?)?.toDouble(),
      exercises: exercises,
    );
  }

  Map<String, Object?> _templateRow(
    String userId,
    ExerciseTemplate template,
    Map<String, dynamic>? remote,
  ) {
    final localCategory = template.category?.trim();
    final remoteCategory = _stringOrNull(remote?['category']);
    final remoteRepCount = (remote?['pr_rep_count'] as num?)?.toInt();
    return {
      'user_id': userId,
      'normalized_name': template.normalizedName,
      'name': template.name,
      'category': localCategory == null || localCategory.isEmpty
          ? remoteCategory
          : localCategory,
      'exercise_type': template.exerciseType.value,
      'pr_rep_count': template.prRepCount ?? remoteRepCount,
      'created_at': template.createdAt.toUtc().toIso8601String(),
      'updated_at': template.updatedAt.toUtc().toIso8601String(),
      'deleted_at': template.deletedAt?.toUtc().toIso8601String(),
    };
  }

  ExerciseTemplate _templateFromRow(
    Map<String, dynamic> row,
    ExerciseTemplate? local,
  ) {
    final createdAt = _parseDate(row['created_at']) ?? DateTime.now().toUtc();
    final deletedAt = _parseDate(row['deleted_at']);
    final remoteCategory = _stringOrNull(row['category']);
    final remoteRepCount = (row['pr_rep_count'] as num?)?.toInt();
    return ExerciseTemplate(
      id: local?.id ?? const Uuid().v4(),
      name: row['name'] as String? ?? row['normalized_name'] as String,
      normalizedName: row['normalized_name'] as String,
      category: deletedAt == null
          ? remoteCategory ?? local?.category
          : remoteCategory,
      exerciseType: ExerciseType.fromValue(row['exercise_type']),
      prRepCount: deletedAt == null
          ? remoteRepCount ?? local?.prRepCount
          : remoteRepCount,
      createdAt: createdAt,
      updatedAt: _parseDate(row['updated_at']) ?? createdAt,
      deletedAt: deletedAt,
    );
  }

  Future<void> _pushRoutine(String userId, Routine routine) async {
    await _client.from('routines').upsert({
      'id': routine.id,
      'user_id': userId,
      'name': routine.name,
      'visibility': routine.visibility.value,
      'created_at': routine.createdAt.toUtc().toIso8601String(),
      'updated_at': routine.updatedAt.toUtc().toIso8601String(),
      'deleted_at': routine.deletedAt?.toUtc().toIso8601String(),
    }, onConflict: 'id');

    await _client
        .from('routine_exercises')
        .delete()
        .eq('routine_id', routine.id);

    if (routine.deletedAt != null) return;

    final exerciseRows = <Map<String, dynamic>>[
      for (var i = 0; i < routine.exercises.length; i++)
        {
          'id': routine.exercises[i].id,
          'user_id': userId,
          'routine_id': routine.id,
          'name': routine.exercises[i].name,
          'position': i,
          'set_count': routine.exercises[i].setCount < 1
              ? 1
              : routine.exercises[i].setCount,
        },
    ];

    if (exerciseRows.isNotEmpty) {
      await _client
          .from('routine_exercises')
          .upsert(exerciseRows, onConflict: 'id');
    }
  }

  Future<Routine> _pullRoutine(Map<String, dynamic> row) async {
    final id = row['id'] as String;
    final deletedAt = _parseDate(row['deleted_at']);

    final exerciseRows = deletedAt == null
        ? await _client
              .from('routine_exercises')
              .select()
              .eq('routine_id', id)
              .order('position')
        : const <Map<String, dynamic>>[];

    return Routine(
      id: id,
      name: row['name'] as String,
      createdAt: _parseDate(row['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now().toUtc(),
      deletedAt: deletedAt,
      visibility: ContentVisibility.fromValue(row['visibility']),
      exercises: [
        for (final exerciseRow in exerciseRows)
          RoutineExercise(
            id: (Map<String, dynamic>.from(exerciseRow as Map))['id'] as String,
            name: exerciseRow['name'] as String,
            setCount: (exerciseRow['set_count'] as num?)?.toInt() ?? 1,
          ),
      ],
    );
  }

  ManualPrSyncRecord _manualPrFromRow(Map<String, dynamic> row) {
    final date = _parseDate(row['date']) ?? DateTime.now().toUtc();
    return ManualPrSyncRecord(
      id: row['id'] as String,
      exerciseName: row['exercise_name'] as String,
      normalizedName: row['normalized_name'] as String,
      repCount: (row['rep_count'] as num).toInt(),
      weight: (row['weight'] as num).toDouble(),
      date: date,
      updatedAt: _parseDate(row['updated_at']) ?? date,
      deletedAt: _parseDate(row['deleted_at']),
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

  String? _stringOrNull(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  DateTime? _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
