import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/models/friendship.dart';
import 'package:virtus_app/repositories/activity_repository.dart';

class FakeActivityRepository implements ActivityRepository {
  FakeActivityRepository({
    this.available = true,
    List<ActivityWorkout> workouts = const [],
    List<ActivityRecord> records = const [],
    Map<String, List<WorkoutComment>> comments = const {},
    this.loadError,
    this.likeError,
    this.loadCommentsError,
    this.addCommentError,
    this.deleteCommentError,
  }) : _workouts = [...workouts],
       _records = [...records],
       _comments = {
         for (final entry in comments.entries) entry.key: [...entry.value],
       };

  bool available;
  final List<ActivityWorkout> _workouts;
  final List<ActivityRecord> _records;
  final Map<String, List<WorkoutComment>> _comments;
  Object? loadError;
  Object? likeError;
  Object? loadCommentsError;
  Object? addCommentError;
  Object? deleteCommentError;

  int loadCount = 0;
  int setLikeCount = 0;
  int loadCommentsCount = 0;
  int addCommentCount = 0;
  int deleteCommentCount = 0;
  String? lastLikedWorkoutId;
  bool? lastLikedValue;
  String? lastLoadedCommentsWorkoutId;
  String? lastCommentWorkoutId;
  String? lastCommentBody;
  String? lastDeletedCommentId;

  List<ActivityWorkout> get workouts => List.unmodifiable(_workouts);
  List<ActivityRecord> get records => List.unmodifiable(_records);

  List<WorkoutComment> commentsFor(String workoutId) =>
      List.unmodifiable(_comments[workoutId] ?? const []);

  @override
  bool get isAvailable => available;

  @override
  Future<ActivityFeed> loadFeed({int limit = 20}) async {
    loadCount++;
    if (loadError != null) throw loadError!;
    return ActivityFeed(workouts: [..._workouts], records: [..._records]);
  }

  @override
  Future<void> setLike({required String workoutId, required bool liked}) async {
    setLikeCount++;
    lastLikedWorkoutId = workoutId;
    lastLikedValue = liked;
    if (likeError != null) throw likeError!;

    final index = _workouts.indexWhere((workout) => workout.id == workoutId);
    if (index == -1) return;
    final previous = _workouts[index];
    _workouts[index] = previous.copyWith(
      likedByMe: liked,
      likeCount: liked
          ? previous.likeCount + 1
          : (previous.likeCount > 0 ? previous.likeCount - 1 : 0),
    );
  }

  @override
  Future<List<WorkoutComment>> loadComments(String workoutId) async {
    loadCommentsCount++;
    lastLoadedCommentsWorkoutId = workoutId;
    if (loadCommentsError != null) throw loadCommentsError!;
    return [...?_comments[workoutId]];
  }

  @override
  Future<WorkoutComment> addComment({
    required String workoutId,
    required String body,
  }) async {
    addCommentCount++;
    lastCommentWorkoutId = workoutId;
    lastCommentBody = body;
    if (addCommentError != null) throw addCommentError!;

    final comment = WorkoutComment(
      id: 'comment-new-$addCommentCount',
      workoutId: workoutId,
      author: const FriendUser(
        id: 'user-1',
        displayName: 'You',
        username: 'you',
      ),
      body: body,
      createdAt: DateTime.now(),
      isMine: true,
      canDelete: true,
    );
    _comments.putIfAbsent(workoutId, () => []).add(comment);
    _bumpCommentCount(workoutId, 1);
    return comment;
  }

  @override
  Future<void> deleteComment(String commentId) async {
    deleteCommentCount++;
    lastDeletedCommentId = commentId;
    if (deleteCommentError != null) throw deleteCommentError!;

    for (final entry in _comments.entries) {
      final removed = entry.value.where((comment) => comment.id == commentId);
      if (removed.isEmpty) continue;
      entry.value.removeWhere((comment) => comment.id == commentId);
      _bumpCommentCount(entry.key, -1);
      return;
    }
  }

  void _bumpCommentCount(String workoutId, int delta) {
    final index = _workouts.indexWhere((workout) => workout.id == workoutId);
    if (index == -1) return;
    final previous = _workouts[index];
    _workouts[index] = previous.copyWith(
      commentCount: (previous.commentCount + delta).clamp(0, 1 << 31).toInt(),
    );
  }
}
