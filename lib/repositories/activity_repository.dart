import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/friends_repository.dart';

class ActivityFailure implements Exception {
  const ActivityFailure(this.message);

  final String message;

  @override
  String toString() => 'ActivityFailure: $message';
}

abstract class ActivityRepository {
  bool get isAvailable;

  Future<ActivityFeed> loadFeed({int limit = 20});

  Future<void> setLike({required String workoutId, required bool liked});
}

class NoopActivityRepository implements ActivityRepository {
  const NoopActivityRepository();

  @override
  bool get isAvailable => false;

  @override
  Future<ActivityFeed> loadFeed({int limit = 20}) async => ActivityFeed.empty;

  @override
  Future<void> setLike({required String workoutId, required bool liked}) {
    throw const ActivityFailure('Sign in to like workouts.');
  }
}

class SupabaseActivityRepository implements ActivityRepository {
  SupabaseActivityRepository(this._friends, {SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final FriendsRepository _friends;
  final SupabaseClient _client;

  @override
  bool get isAvailable => _client.auth.currentUser != null;

  @override
  Future<ActivityFeed> loadFeed({int limit = 20}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ActivityFailure('Sign in to see friend activity.');
    }

    final friends = await _friends.loadFriends();
    if (friends.isEmpty) return ActivityFeed.empty;
    final actors = {for (final friend in friends) friend.id: friend};
    final friendIds = actors.keys.toList();

    final workoutRows = await _client
        .from('workouts')
        .select(
          'id,user_id,name,date,exercise_count,set_count,total_volume,'
          'show_details,updated_at',
        )
        .inFilter('user_id', friendIds)
        .eq('status', 'completed')
        .isFilter('deleted_at', null)
        .order('date', ascending: false)
        .limit(limit);

    final workoutIds = [
      for (final row in workoutRows) (row as Map)['id'] as String,
    ];

    final likes = workoutIds.isEmpty
        ? const <dynamic>[]
        : await _client
              .from('workout_likes')
              .select('workout_id,user_id')
              .inFilter('workout_id', workoutIds);

    final likeCounts = <String, int>{};
    final likedByMe = <String>{};
    for (final row in likes) {
      final map = Map<String, dynamic>.from(row as Map);
      final workoutId = map['workout_id'] as String;
      likeCounts[workoutId] = (likeCounts[workoutId] ?? 0) + 1;
      if (map['user_id'] == user.id) likedByMe.add(workoutId);
    }

    final workouts = [
      for (final row in workoutRows)
        _workoutFromMap(
          Map<String, dynamic>.from(row as Map),
          actors,
          likeCounts,
          likedByMe,
        ),
    ];

    final recordRows = await _client
        .from('profile_personal_records')
        .select(
          'user_id,exercise_name,best_weight,best_weight_reps,'
          'best_e1rm,best_e1rm_weight,best_e1rm_reps,updated_at',
        )
        .inFilter('user_id', friendIds)
        .order('updated_at', ascending: false)
        .limit(10);

    return ActivityFeed(
      workouts: workouts,
      records: [
        for (final row in recordRows)
          _recordFromMap(Map<String, dynamic>.from(row as Map), actors),
      ],
    );
  }

  @override
  Future<void> setLike({required String workoutId, required bool liked}) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ActivityFailure('Sign in to like workouts.');
    }

    if (liked) {
      await _client
          .from('workout_likes')
          .upsert(
            {'workout_id': workoutId, 'user_id': user.id},
            onConflict: 'workout_id,user_id',
            ignoreDuplicates: true,
          );
      return;
    }

    await _client
        .from('workout_likes')
        .delete()
        .eq('workout_id', workoutId)
        .eq('user_id', user.id);
  }

  ActivityWorkout _workoutFromMap(
    Map<String, dynamic> row,
    Map<String, FriendUser> actors,
    Map<String, int> likeCounts,
    Set<String> likedByMe,
  ) {
    final id = row['id'] as String;
    final userId = row['user_id'] as String;
    return ActivityWorkout(
      id: id,
      actor: actors[userId] ?? FriendUser(id: userId),
      name: row['name'] as String? ?? 'Workout',
      date: _parseDate(row['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      exerciseCount: (row['exercise_count'] as num?)?.toInt() ?? 0,
      setCount: (row['set_count'] as num?)?.toInt() ?? 0,
      totalVolume: (row['total_volume'] as num?)?.toDouble() ?? 0,
      showDetails: row['show_details'] as bool? ?? false,
      likeCount: likeCounts[id] ?? 0,
      likedByMe: likedByMe.contains(id),
    );
  }

  ActivityRecord _recordFromMap(
    Map<String, dynamic> row,
    Map<String, FriendUser> actors,
  ) {
    final userId = row['user_id'] as String;
    return ActivityRecord(
      actor: actors[userId] ?? FriendUser(id: userId),
      exerciseName: row['exercise_name'] as String? ?? '',
      bestWeight: (row['best_weight'] as num?)?.toDouble() ?? 0,
      bestWeightReps: (row['best_weight_reps'] as num?)?.toInt() ?? 0,
      bestE1rm: (row['best_e1rm'] as num?)?.toDouble() ?? 0,
      bestE1rmWeight: (row['best_e1rm_weight'] as num?)?.toDouble() ?? 0,
      bestE1rmReps: (row['best_e1rm_reps'] as num?)?.toInt() ?? 0,
      updatedAt:
          _parseDate(row['updated_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

DateTime? _parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String activityErrorMessage(Object error) {
  if (error is ActivityFailure) return error.message;

  final message = error.toString().toLowerCase();
  if (message.contains('permission denied') ||
      message.contains('row-level security')) {
    return 'You cannot see or like this workout.';
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not update activity. Please try again.';
}
