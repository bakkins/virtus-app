import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';

class ProfileContentFailure implements Exception {
  const ProfileContentFailure(this.message);

  final String message;

  @override
  String toString() => 'ProfileContentFailure: $message';
}

class MemberPersonalRecord {
  const MemberPersonalRecord({
    required this.exerciseName,
    required this.setCount,
    required this.bestWeight,
    required this.bestWeightReps,
    required this.bestE1rm,
    required this.bestE1rmWeight,
    required this.bestE1rmReps,
    required this.bestVolume,
    required this.bestVolumeWeight,
    required this.bestVolumeReps,
    required this.bestReps,
    required this.bestRepsWeight,
  });

  final String exerciseName;
  final int setCount;
  final double bestWeight;
  final int bestWeightReps;
  final double bestE1rm;
  final double bestE1rmWeight;
  final int bestE1rmReps;
  final double bestVolume;
  final double bestVolumeWeight;
  final int bestVolumeReps;
  final int bestReps;
  final double bestRepsWeight;

  factory MemberPersonalRecord.fromMap(Map<String, dynamic> map) =>
      MemberPersonalRecord(
        exerciseName: map['exercise_name'] as String? ?? '',
        setCount: (map['set_count'] as num?)?.toInt() ?? 0,
        bestWeight: (map['best_weight'] as num?)?.toDouble() ?? 0,
        bestWeightReps: (map['best_weight_reps'] as num?)?.toInt() ?? 0,
        bestE1rm: (map['best_e1rm'] as num?)?.toDouble() ?? 0,
        bestE1rmWeight: (map['best_e1rm_weight'] as num?)?.toDouble() ?? 0,
        bestE1rmReps: (map['best_e1rm_reps'] as num?)?.toInt() ?? 0,
        bestVolume: (map['best_volume'] as num?)?.toDouble() ?? 0,
        bestVolumeWeight: (map['best_volume_weight'] as num?)?.toDouble() ?? 0,
        bestVolumeReps: (map['best_volume_reps'] as num?)?.toInt() ?? 0,
        bestReps: (map['best_reps'] as num?)?.toInt() ?? 0,
        bestRepsWeight: (map['best_reps_weight'] as num?)?.toDouble() ?? 0,
      );
}

class MemberWorkoutSummary {
  const MemberWorkoutSummary({
    required this.id,
    required this.name,
    required this.date,
    required this.exerciseCount,
    required this.setCount,
    required this.totalVolume,
    required this.visibility,
    required this.showDetails,
  });

  final String id;
  final String name;
  final DateTime date;
  final int exerciseCount;
  final int setCount;
  final double totalVolume;
  final ContentVisibility visibility;
  final bool showDetails;

  factory MemberWorkoutSummary.fromMap(Map<String, dynamic> map) =>
      MemberWorkoutSummary(
        id: map['id'] as String,
        name: map['name'] as String? ?? 'Workout',
        date: _parseDate(map['date']) ?? DateTime.now(),
        exerciseCount: (map['exercise_count'] as num?)?.toInt() ?? 0,
        setCount: (map['set_count'] as num?)?.toInt() ?? 0,
        totalVolume: (map['total_volume'] as num?)?.toDouble() ?? 0,
        visibility: ContentVisibility.fromValue(map['visibility']),
        showDetails: map['show_details'] as bool? ?? false,
      );
}

class MemberRoutineExercise {
  const MemberRoutineExercise({required this.name, required this.setCount});

  final String name;
  final int setCount;

  factory MemberRoutineExercise.fromMap(Map<String, dynamic> map) =>
      MemberRoutineExercise(
        name: map['name'] as String? ?? '',
        setCount: (map['set_count'] as num?)?.toInt() ?? 1,
      );
}

class MemberRoutine {
  const MemberRoutine({
    required this.id,
    required this.name,
    required this.updatedAt,
    required this.exercises,
  });

  final String id;
  final String name;
  final DateTime updatedAt;
  final List<MemberRoutineExercise> exercises;

  int get exerciseCount => exercises.length;

  factory MemberRoutine.fromMap(
    Map<String, dynamic> map,
    List<MemberRoutineExercise> exercises,
  ) => MemberRoutine(
    id: map['id'] as String,
    name: map['name'] as String? ?? 'Routine',
    updatedAt: _parseDate(map['updated_at']) ?? DateTime.now(),
    exercises: exercises,
  );
}

class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.displayName,
    required this.username,
    required this.avatarUrl,
    required this.bio,
    required this.personalRecords,
    required this.recentWorkouts,
    required this.routines,
  });

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String bio;
  final List<MemberPersonalRecord> personalRecords;
  final List<MemberWorkoutSummary> recentWorkouts;
  final List<MemberRoutine> routines;

  String get handle =>
      username == null || username!.isEmpty ? displayName : '@$username';

  String get initials {
    final name = displayName.trim();
    if (name.isEmpty) {
      final handle = username?.trim() ?? '';
      return handle.isEmpty ? '?' : handle.substring(0, 1).toUpperCase();
    }
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

abstract class ProfileContentRepository {
  bool get isAvailable;

  Future<MemberProfile?> loadMember(String userId);

  Future<Workout?> loadWorkoutDetail(String workoutId);
}

class NoopProfileContentRepository implements ProfileContentRepository {
  const NoopProfileContentRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<MemberProfile?> loadMember(String userId) async => null;

  @override
  Future<Workout?> loadWorkoutDetail(String workoutId) async => null;
}

class SupabaseProfileContentRepository implements ProfileContentRepository {
  SupabaseProfileContentRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<MemberProfile?> loadMember(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (row == null) return null;

    final profile = Map<String, dynamic>.from(row);

    final prRows = await _client
        .from('profile_personal_records')
        .select()
        .eq('user_id', userId)
        .order('best_e1rm', ascending: false)
        .limit(30);

    final workoutRows = await _client
        .from('workouts')
        .select(
          'id,name,date,exercise_count,set_count,total_volume,'
          'visibility,show_details',
        )
        .eq('user_id', userId)
        .eq('status', 'completed')
        .isFilter('deleted_at', null)
        .order('date', ascending: false)
        .limit(10);

    final routineRows = await _client
        .from('routines')
        .select('id,name,updated_at')
        .eq('user_id', userId)
        .isFilter('deleted_at', null)
        .order('updated_at', ascending: false)
        .limit(10);
    final routineIds = [
      for (final row in routineRows)
        (Map<String, dynamic>.from(row as Map))['id'] as String,
    ];
    final exercisesByRoutine = <String, List<MemberRoutineExercise>>{};
    if (routineIds.isNotEmpty) {
      final exerciseRows = await _client
          .from('routine_exercises')
          .select()
          .inFilter('routine_id', routineIds)
          .order('position');
      for (final row in exerciseRows) {
        final map = Map<String, dynamic>.from(row as Map);
        final routineId = map['routine_id'] as String;
        exercisesByRoutine
            .putIfAbsent(routineId, () => [])
            .add(MemberRoutineExercise.fromMap(map));
      }
    }

    final routines = <MemberRoutine>[];
    for (final routine in routineRows) {
      final map = Map<String, dynamic>.from(routine as Map);
      final routineId = map['id'] as String;
      routines.add(
        MemberRoutine.fromMap(map, exercisesByRoutine[routineId] ?? const []),
      );
    }

    return MemberProfile(
      id: profile['id'] as String,
      displayName: profile['display_name'] as String? ?? '',
      username: profile['username'] as String?,
      avatarUrl: profile['avatar_url'] as String?,
      bio: profile['bio'] as String? ?? '',
      personalRecords: [
        for (final pr in prRows)
          MemberPersonalRecord.fromMap(Map<String, dynamic>.from(pr as Map)),
      ],
      recentWorkouts: [
        for (final workout in workoutRows)
          MemberWorkoutSummary.fromMap(
            Map<String, dynamic>.from(workout as Map),
          ),
      ],
      routines: routines,
    );
  }

  @override
  Future<Workout?> loadWorkoutDetail(String workoutId) async {
    final row = await _client
        .from('workouts')
        .select()
        .eq('id', workoutId)
        .maybeSingle();
    if (row == null) return null;

    final workout = Map<String, dynamic>.from(row);
    final exerciseRows = await _client
        .from('workout_exercises')
        .select()
        .eq('workout_id', workoutId)
        .order('position');

    final exercises = <Exercise>[];
    for (final exerciseRow in exerciseRows) {
      final exercise = Map<String, dynamic>.from(exerciseRow as Map);
      final exerciseId = exercise['id'] as String;
      final setRows = await _client
          .from('workout_sets')
          .select()
          .eq('exercise_id', exerciseId)
          .order('position');

      exercises.add(
        Exercise(
          id: exerciseId,
          name: exercise['name'] as String? ?? '',
          sets: [
            for (final setRow in setRows)
              WorkoutSet(
                id: (Map<String, dynamic>.from(setRow as Map))['id'] as String?,
                weight: (setRow['weight'] as num).toDouble(),
                reps: (setRow['reps'] as num).toInt(),
                rir: (setRow['rir'] as num).toInt(),
              ),
          ],
        ),
      );
    }

    return Workout(
      id: workout['id'] as String,
      name: workout['name'] as String? ?? 'Workout',
      date: _parseDate(workout['date']) ?? DateTime.now(),
      createdAt: _parseDate(workout['created_at']),
      updatedAt: _parseDate(workout['updated_at']),
      visibility: ContentVisibility.fromValue(workout['visibility']),
      showDetails: workout['show_details'] as bool? ?? false,
      exercises: exercises,
    );
  }
}

DateTime? _parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String profileContentErrorMessage(Object error) {
  if (error is ProfileContentFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not load this profile. Please try again.';
}
