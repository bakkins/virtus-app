import 'package:virtus_app/domain/progression_rules.dart';
import 'package:virtus_app/models/progression.dart';

ProgressionStatus progressionStatus({
  required ExerciseSession? previous,
  required ExerciseSession latest,
  required double? strengthChange,
  required double? avgRirChange,
}) {
  if (previous == null) return ProgressionStatus.newLift;

  final progressing =
      (strengthChange != null &&
          strengthChange > ProgressionRules.strengthProgressBuffer) ||
      (strengthChange != null &&
          strengthChange >= ProgressionRules.strengthHoldBuffer &&
          avgRirChange != null &&
          avgRirChange >= ProgressionRules.rirProgressThreshold);
  if (progressing) return ProgressionStatus.progressing;

  final falling =
      (strengthChange != null &&
          strengthChange < ProgressionRules.strengthFallBuffer) ||
      (latest.avgReps < previous.avgReps &&
          avgRirChange != null &&
          avgRirChange <= ProgressionRules.rirFallThreshold);
  if (falling) return ProgressionStatus.falling;

  return ProgressionStatus.holding;
}
