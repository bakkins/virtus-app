import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';

abstract class WorkoutRepository {
  Future<Workout?> loadCurrent();
  Future<void> saveCurrent(Workout workout);
  Future<void> saveWorkout(Workout workout);
  Future<List<Workout>> loadHistory();
  Future<List<Workout>> loadCompletedForSync();
  Future<void> replaceSyncedWorkout(Workout workout);
  Future<void> updateWorkoutSharing(
    String id, {
    required ContentVisibility visibility,
    required bool showDetails,
  });
  Future<void> deleteWorkout(String id);
}
