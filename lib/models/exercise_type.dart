enum ExerciseType {
  weighted,
  bodyweight,
  assisted;

  String get value => switch (this) {
    ExerciseType.weighted => 'weighted',
    ExerciseType.bodyweight => 'bodyweight',
    ExerciseType.assisted => 'assisted',
  };

  static ExerciseType fromValue(Object? value) => switch (value) {
    'bodyweight' => ExerciseType.bodyweight,
    'assisted' => ExerciseType.assisted,
    _ => ExerciseType.weighted,
  };

  bool get isBodyweight => this == ExerciseType.bodyweight;
  bool get isAssisted => this == ExerciseType.assisted;
  bool get usesBodyweight => isBodyweight || isAssisted;
}

/// Load used for strength and volume calculations.
///
/// Weighted exercises use the entered weight. Bodyweight exercises add the
/// user's bodyweight, and assisted exercises subtract the assistance.
double effectiveWeight({
  required ExerciseType type,
  required double weight,
  double? bodyweight,
}) {
  final base = bodyweight ?? 0;
  return switch (type) {
    ExerciseType.weighted => weight,
    ExerciseType.bodyweight => base + weight,
    ExerciseType.assisted =>
      (base - weight).clamp(0, double.infinity).toDouble(),
  };
}
