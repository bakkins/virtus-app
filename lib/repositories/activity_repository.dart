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

  Future<List<WorkoutComment>> loadComments(String workoutId);

  Future<WorkoutComment> addComment({
    required String workoutId,
    required String body,
  });

  Future<void> deleteComment(String commentId);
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

  @override
  Future<List<WorkoutComment>> loadComments(String workoutId) async => const [];

  @override
  Future<WorkoutComment> addComment({
    required String workoutId,
    required String body,
  }) {
    throw const ActivityFailure('Sign in to comment on workouts.');
  }

  @override
  Future<void> deleteComment(String commentId) {
    throw const ActivityFailure('Sign in to comment on workouts.');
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

    final commentRows = workoutIds.isEmpty
        ? const <dynamic>[]
        : await _client
              .from('workout_comments')
              .select('workout_id')
              .inFilter('workout_id', workoutIds);

    final commentCounts = <String, int>{};
    for (final row in commentRows) {
      final workoutId =
          Map<String, dynamic>.from(row as Map)['workout_id'] as String;
      commentCounts[workoutId] = (commentCounts[workoutId] ?? 0) + 1;
    }

    final workouts = [
      for (final row in workoutRows)
        _workoutFromMap(
          Map<String, dynamic>.from(row as Map),
          actors,
          likeCounts,
          likedByMe,
          commentCounts,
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

  @override
  Future<List<WorkoutComment>> loadComments(String workoutId) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ActivityFailure('Sign in to comment on workouts.');
    }

    final rows = await _client
        .from('workout_comments')
        .select('id,workout_id,user_id,body,created_at')
        .eq('workout_id', workoutId)
        .order('created_at', ascending: true);
    final comments = [
      for (final row in rows) Map<String, dynamic>.from(row as Map),
    ];

    final workoutRow = await _client
        .from('workouts')
        .select('user_id')
        .eq('id', workoutId)
        .maybeSingle();
    final ownerId = workoutRow == null
        ? null
        : Map<String, dynamic>.from(workoutRow)['user_id'] as String?;

    final profiles = await _loadProfiles({
      for (final comment in comments) comment['user_id'] as String,
    });

    return [
      for (final comment in comments)
        _commentFromMap(comment, profiles, user.id, ownerId),
    ];
  }

  @override
  Future<WorkoutComment> addComment({
    required String workoutId,
    required String body,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ActivityFailure('Sign in to comment on workouts.');
    }

    final text = body.trim();
    if (text.isEmpty) {
      throw const ActivityFailure('Write a comment first.');
    }
    if (text.length > 1000) {
      throw const ActivityFailure('Comments are limited to 1000 characters.');
    }

    final row = await _client
        .from('workout_comments')
        .insert({'workout_id': workoutId, 'user_id': user.id, 'body': text})
        .select('id,workout_id,user_id,body,created_at')
        .single();
    final comment = Map<String, dynamic>.from(row);
    final profiles = await _loadProfiles({user.id});

    return _commentFromMap(comment, profiles, user.id);
  }

  @override
  Future<void> deleteComment(String commentId) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ActivityFailure('Sign in to comment on workouts.');
    }

    await _client.from('workout_comments').delete().eq('id', commentId);
  }

  WorkoutComment _commentFromMap(
    Map<String, dynamic> row,
    Map<String, FriendUser> profiles,
    String currentUserId, [
    String? workoutOwnerId,
  ]) {
    final userId = row['user_id'] as String;
    return WorkoutComment(
      id: row['id'] as String,
      workoutId: row['workout_id'] as String,
      author: profiles[userId] ?? FriendUser(id: userId, displayName: 'Member'),
      body: row['body'] as String? ?? '',
      createdAt:
          _parseDate(row['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isMine: userId == currentUserId,
      canDelete: userId == currentUserId || workoutOwnerId == currentUserId,
    );
  }

  Future<Map<String, FriendUser>> _loadProfiles(Set<String> ids) async {
    if (ids.isEmpty) return const {};

    final rows = await _client
        .from('profiles')
        .select('id,display_name,username,avatar_url')
        .inFilter('id', ids.toList());

    return {
      for (final row in rows)
        (Map<String, dynamic>.from(row as Map)['id'] as String): _profileToUser(
          Map<String, dynamic>.from(row as Map),
        ),
    };
  }

  FriendUser _profileToUser(Map<String, dynamic> row) => FriendUser(
    id: row['id'] as String,
    displayName: row['display_name'] as String? ?? '',
    username: row['username'] as String?,
    avatarUrl: row['avatar_url'] as String?,
  );

  ActivityWorkout _workoutFromMap(
    Map<String, dynamic> row,
    Map<String, FriendUser> actors,
    Map<String, int> likeCounts,
    Set<String> likedByMe,
    Map<String, int> commentCounts,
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
      commentCount: commentCounts[id] ?? 0,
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
  if (message.contains('check constraint') ||
      message.contains('workout_comments_body_check')) {
    return 'Comments must be between 1 and 1000 characters.';
  }
  if (message.contains('permission denied') ||
      message.contains('row-level security')) {
    return 'You cannot see or comment on this workout.';
  }
  if (message.contains('failed host lookup') ||
      message.contains('connection failed') ||
      message.contains('network') ||
      message.contains('socket')) {
    return 'Cannot reach the server. Check your connection and Supabase config.';
  }
  return 'Could not update activity. Please try again.';
}
