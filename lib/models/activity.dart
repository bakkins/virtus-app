import 'package:virtus_app/models/friendship.dart';

/// A friend's shared workout as shown in the activity feed.
class ActivityWorkout {
  const ActivityWorkout({
    required this.id,
    required this.actor,
    required this.name,
    required this.date,
    required this.exerciseCount,
    required this.setCount,
    required this.totalVolume,
    required this.showDetails,
    required this.likeCount,
    required this.likedByMe,
    this.commentCount = 0,
  });

  final String id;
  final FriendUser actor;
  final String name;
  final DateTime date;
  final int exerciseCount;
  final int setCount;
  final double totalVolume;
  final bool showDetails;
  final int likeCount;
  final bool likedByMe;
  final int commentCount;

  ActivityWorkout copyWith({
    int? likeCount,
    bool? likedByMe,
    int? commentCount,
  }) => ActivityWorkout(
    id: id,
    actor: actor,
    name: name,
    date: date,
    exerciseCount: exerciseCount,
    setCount: setCount,
    totalVolume: totalVolume,
    showDetails: showDetails,
    likeCount: likeCount ?? this.likeCount,
    likedByMe: likedByMe ?? this.likedByMe,
    commentCount: commentCount ?? this.commentCount,
  );
}

/// A comment left by a user on a shared workout.
class WorkoutComment {
  const WorkoutComment({
    required this.id,
    required this.workoutId,
    required this.author,
    required this.body,
    required this.createdAt,
    required this.isMine,
    this.canDelete = false,
  });

  final String id;
  final String workoutId;
  final FriendUser author;
  final String body;
  final DateTime createdAt;
  final bool isMine;

  /// True when the viewer wrote the comment or owns the workout.
  final bool canDelete;
}

/// A friend's shared personal record as shown in the activity feed.
class ActivityRecord {
  const ActivityRecord({
    required this.actor,
    required this.exerciseName,
    required this.bestWeight,
    required this.bestWeightReps,
    required this.bestE1rm,
    required this.bestE1rmWeight,
    required this.bestE1rmReps,
    required this.updatedAt,
  });

  final FriendUser actor;
  final String exerciseName;
  final double bestWeight;
  final int bestWeightReps;
  final double bestE1rm;
  final double bestE1rmWeight;
  final int bestE1rmReps;
  final DateTime updatedAt;
}

class ActivityFeed {
  const ActivityFeed({this.workouts = const [], this.records = const []});

  static const empty = ActivityFeed();

  final List<ActivityWorkout> workouts;
  final List<ActivityRecord> records;

  bool get isEmpty => workouts.isEmpty && records.isEmpty;
}
