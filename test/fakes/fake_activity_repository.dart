import 'package:virtus_app/models/activity.dart';
import 'package:virtus_app/repositories/activity_repository.dart';

class FakeActivityRepository implements ActivityRepository {
  FakeActivityRepository({
    this.available = true,
    List<ActivityWorkout> workouts = const [],
    List<ActivityRecord> records = const [],
    this.loadError,
    this.likeError,
  }) : _workouts = [...workouts],
       _records = [...records];

  bool available;
  final List<ActivityWorkout> _workouts;
  final List<ActivityRecord> _records;
  Object? loadError;
  Object? likeError;

  int loadCount = 0;
  int setLikeCount = 0;
  String? lastLikedWorkoutId;
  bool? lastLikedValue;

  List<ActivityWorkout> get workouts => List.unmodifiable(_workouts);
  List<ActivityRecord> get records => List.unmodifiable(_records);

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
}
