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
