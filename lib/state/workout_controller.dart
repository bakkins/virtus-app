import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/workout_repository.dart';

class WorkoutController extends ChangeNotifier {
  Workout _workout;
  final WorkoutRepository _repository;
  final StatisticsRepository? _statisticsRepository;
  final Map<String, Future<LastSession?>> _hintFutures = {};
  final Map<String, String?> _templateIds = {};
  Timer? _saveTimer;
  Future<void>? _saveFuture;
  String? _sourceRoutineName;

  bool get startedFromRoutine => _sourceRoutineName != null;
  String? get sourceRoutineName => _sourceRoutineName;

  WorkoutController({
    Workout? workout,
    required this._repository,
    this._statisticsRepository,
  }) : _workout =
           workout ??
           Workout(
             name: 'Today\'s workout',
             date: DateTime.now(),
             exercises: [],
           );

  void _notify() {
    _workout.updatedAt = DateTime.now();
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      _saveFuture = _repository.saveCurrent(_workout).catchError((_) {});
    });
  }

  Workout get workout => _workout;

  List<Exercise> get exercises => List.unmodifiable(_workout.exercises);

  /// Replaces the current draft, e.g. after switching local accounts.
  void replaceWorkout(Workout? workout) {
    _saveTimer?.cancel();
    _saveFuture = null;
    _sourceRoutineName = null;
    _workout =
        workout ??
        Workout(name: 'Today\'s workout', date: DateTime.now(), exercises: []);
    invalidateHints();
    notifyListeners();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  void addExercise(
    String name, {
    ExerciseType exerciseType = ExerciseType.weighted,
  }) {
    _workout.exercises.add(
      Exercise(
        name: name,
        exerciseType: exerciseType,
        sets: [WorkoutSet(weight: 0, reps: 0, rir: 0)],
      ),
    );
    _notify();
  }

  void startRoutine(Routine routine) {
    _sourceRoutineName = routine.name;
    _workout.name = routine.name;
    _workout.exercises = [
      for (final planned in routine.exercises)
        Exercise(
          name: planned.name,
          sets: [
            for (
              var i = 0;
              i < (planned.setCount < 1 ? 1 : planned.setCount);
              i++
            )
              WorkoutSet(weight: 0, reps: 0, rir: 0),
          ],
        ),
    ];
    _notify();
  }

  void updateSet(
    int exerciseIndex,
    int setIndex, {
    double? weight,
    int? reps,
    int? rir,
  }) {
    final exercise = _workout.exercises[exerciseIndex];
    if (setIndex < 0 || setIndex >= exercise.sets.length) return;
    final set = exercise.sets[setIndex];
    if (weight != null) set.weight = weight;
    if (reps != null) set.reps = reps;
    if (rir != null) set.rir = rir;
    _notify();
  }

  void addSet(int exerciseIndex, {SetHint? hint}) {
    if (exerciseIndex < 0 || exerciseIndex >= _workout.exercises.length) return;
    final exercise = _workout.exercises[exerciseIndex];
    final previous = exercise.sets.isEmpty ? null : exercise.sets.last;
    exercise.sets.add(
      hint != null
          ? WorkoutSet(weight: hint.weight, reps: hint.reps, rir: hint.rir)
          : WorkoutSet(
              weight: previous?.weight ?? 0,
              reps: 0,
              rir: previous?.rir ?? 0,
            ),
    );
    _notify();
  }

  void reorderExercises(int oldIndex, int newIndex) {
    final exercise = _workout.exercises.removeAt(oldIndex);
    _workout.exercises.insert(newIndex, exercise);
    _notify();
  }

  void removeExercise(int exerciseIndex) {
    if (exerciseIndex < 0 || exerciseIndex >= _workout.exercises.length) return;
    _workout.exercises.removeAt(exerciseIndex);
    _notify();
  }

  void removeSet(int exerciseIndex, int setIndex) {
    if (exerciseIndex < 0 || exerciseIndex >= _workout.exercises.length) return;
    final exercise = _workout.exercises[exerciseIndex];
    if (setIndex < 0 || setIndex >= exercise.sets.length) return;
    exercise.sets.removeAt(setIndex);
    _notify();
  }

  Future<LastSession?> lastSessionFor(String exerciseName) {
    final statistics = _statisticsRepository;
    if (statistics == null) return Future.value(null);
    final key = _normalized(exerciseName);
    if (key.isEmpty) return Future.value(null);

    return _hintFutures.putIfAbsent(key, () async {
      final templateId = await _templateIdFor(key, statistics);
      if (templateId == null) return null;
      return statistics.lastSessionForExercise(templateId);
    });
  }

  Future<String?> _templateIdFor(
    String normalizedName,
    StatisticsRepository statistics,
  ) async {
    if (_templateIds.containsKey(normalizedName)) {
      return _templateIds[normalizedName];
    }

    final templates = await statistics.savedExercises();
    for (final template in templates) {
      _templateIds[_normalized(template.name)] = template.id;
    }
    if (!_templateIds.containsKey(normalizedName)) {
      _templateIds[normalizedName] = null;
    }
    return _templateIds[normalizedName];
  }

  void invalidateHints() {
    _hintFutures.clear();
    _templateIds.clear();
  }

  void applyLastSession(int exerciseIndex, LastSession session) {
    if (exerciseIndex < 0 || exerciseIndex >= _workout.exercises.length) return;
    _workout.exercises[exerciseIndex].sets = [
      for (final hint in session.sets)
        WorkoutSet(weight: hint.weight, reps: hint.reps, rir: hint.rir),
    ];
    _notify();
  }

  Future<bool> repeatLastWorkout() async {
    final history = await _repository.loadHistory();
    if (history.isEmpty) return false;

    final last = history.first;
    _workout = Workout(
      name: last.name,
      date: DateTime.now(),
      exercises: [
        for (final exercise in last.exercises)
          Exercise(
            name: exercise.name,
            sets: [
              for (final set in exercise.sets)
                WorkoutSet(weight: set.weight, reps: set.reps, rir: set.rir),
            ],
          ),
      ],
    );
    _sourceRoutineName = null;
    _notify();
    return true;
  }

  String _normalized(String value) => value.trim().toLowerCase();

  Future<bool> finishWorkout() async {
    if (_workout.exercises.isEmpty) return false;

    _saveTimer?.cancel();

    try {
      await _saveFuture;
      await _repository.saveCurrent(_workout);
      await _repository.saveWorkout(_workout);
    } catch (_) {
      return false;
    }

    _workout = Workout(
      name: 'Today\'s workout',
      date: DateTime.now(),
      exercises: [],
    );
    _sourceRoutineName = null;
    _saveFuture = null;
    invalidateHints();

    try {
      await _repository.saveCurrent(_workout);
    } catch (_) {}

    notifyListeners();
    return true;
  }
}
