import 'package:virtus_app/domain/progression_rules.dart';
import 'package:virtus_app/models/exercise_type.dart';

class SavedExercise {
  const SavedExercise({
    required this.id,
    required this.name,
    required this.muscleGroup,
    this.exerciseType = ExerciseType.weighted,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final ExerciseType exerciseType;
}

class SetProgress {
  const SetProgress({
    required this.date,
    required this.workoutName,
    required this.exerciseName,
    required this.weight,
    required this.reps,
    required this.rir,
  });

  final DateTime date;
  final String workoutName;
  final String exerciseName;
  final double weight;
  final int reps;
  final int rir;

  double get volume => weight * reps;
  double get estimatedOneRm =>
      weight * (1 + reps / ProgressionRules.strengthRirDivisor);
}

class SetHint {
  const SetHint({required this.weight, required this.reps, required this.rir});

  final double weight;
  final int reps;
  final int rir;
}

class LastSession {
  const LastSession({
    required this.date,
    required this.workoutName,
    required this.sets,
  });

  final DateTime date;
  final String workoutName;
  final List<SetHint> sets;
}

class ManualPr {
  const ManualPr({
    required this.id,
    required this.templateId,
    required this.repCount,
    required this.weight,
    required this.date,
  });

  final String id;
  final String templateId;
  final int repCount;
  final double weight;
  final DateTime date;
}

class PersonalRecord {
  const PersonalRecord({
    required this.templateId,
    required this.exerciseName,
    required this.setCount,
    required this.bestWeight,
    required this.bestEstimatedOneRm,
    required this.bestVolume,
    required this.bestReps,
    this.manualPr,
  });

  final String templateId;
  final String exerciseName;
  final int setCount;
  final SetProgress bestWeight;
  final SetProgress bestEstimatedOneRm;
  final SetProgress bestVolume;
  final SetProgress bestReps;
  final ManualPr? manualPr;
}
