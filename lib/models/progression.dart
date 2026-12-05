import 'package:virtus_app/models/exercise_type.dart';

enum ProgressionStatus {
  progressing,
  holding,
  falling,
  newLift;

  String get label => switch (this) {
    ProgressionStatus.progressing => 'Progressing',
    ProgressionStatus.holding => 'Holding',
    ProgressionStatus.falling => 'Falling',
    ProgressionStatus.newLift => 'New',
  };
}

class SetPerformance {
  const SetPerformance({
    required this.weight,
    required this.reps,
    required this.rir,
    required this.estimatedOneRm,
    required this.volume,
  });

  final double weight;
  final int reps;
  final int rir;
  final double estimatedOneRm;
  final double volume;
}

class ExerciseSession {
  const ExerciseSession({
    required this.workoutId,
    required this.workoutName,
    required this.date,
    required this.strength,
    required this.volume,
    required this.avgRir,
    required this.avgReps,
    required this.sets,
  });

  final String workoutId;
  final String workoutName;
  final DateTime date;
  final double strength;
  final double volume;
  final double avgRir;
  final double avgReps;
  final List<SetPerformance> sets;

  int get setCount => sets.length;
}

class ExerciseProgress {
  const ExerciseProgress({
    required this.templateId,
    required this.name,
    required this.muscleGroup,
    required this.exerciseType,
    required this.status,
    required this.strengthChangePercent,
    required this.sessions,
  });

  final String templateId;
  final String name;
  final String muscleGroup;
  final ExerciseType exerciseType;
  final ProgressionStatus status;
  final double? strengthChangePercent;
  final List<ExerciseSession> sessions;

  ExerciseSession? get latest => sessions.isEmpty ? null : sessions.last;
  ExerciseSession? get previous =>
      sessions.length < 2 ? null : sessions[sessions.length - 2];

  double? get latestVolume => latest?.volume;
  double? get latestStrength => latest?.strength;
}

class MuscleGroupProgress {
  const MuscleGroupProgress({
    required this.muscleGroup,
    required this.exercises,
    required this.workingSetsThisWeek,
    required this.volumeThisWeek,
  });

  final String muscleGroup;
  final List<ExerciseProgress> exercises;
  final int workingSetsThisWeek;
  final double volumeThisWeek;

  int count(ProgressionStatus status) =>
      exercises.where((exercise) => exercise.status == status).length;

  ProgressionStatus get dominantStatus {
    final counts = {
      for (final status in ProgressionStatus.values)
        status: exercises.where((exercise) => exercise.status == status).length,
    };
    final max = counts.values.fold(0, (a, b) => a > b ? a : b);
    if (max == 0) return ProgressionStatus.newLift;
    final leaders = counts.entries
        .where((entry) => entry.value == max)
        .map((entry) => entry.key)
        .toList();
    return leaders.length == 1 ? leaders.first : ProgressionStatus.holding;
  }
}

class StatisticsOverview {
  const StatisticsOverview({
    required this.workoutsThisWeek,
    required this.workingSetsThisWeek,
    required this.volumeThisWeek,
    required this.exercises,
    required this.muscleGroups,
  });

  static const empty = StatisticsOverview(
    workoutsThisWeek: 0,
    workingSetsThisWeek: 0,
    volumeThisWeek: 0,
    exercises: [],
    muscleGroups: [],
  );

  final int workoutsThisWeek;
  final int workingSetsThisWeek;
  final double volumeThisWeek;
  final List<ExerciseProgress> exercises;
  final List<MuscleGroupProgress> muscleGroups;

  int count(ProgressionStatus status) =>
      exercises.where((exercise) => exercise.status == status).length;

  List<ExerciseProgress> get falling => [
    for (final exercise in exercises)
      if (exercise.status == ProgressionStatus.falling) exercise,
  ];
}
