/// Exercises whose personal records are tracked by default.
///
/// The list is only a starting point: users can edit which exercises are
/// tracked from the personal records screen.
const List<String> defaultTrackedPrExercises = <String>[
  'Barbell Bench Press',
  'Back Squat',
  'Deadlift',
  'Overhead Press',
  'Barbell Row',
  'Pull-Up',
  'Romanian Deadlift',
  'Hip Thrust',
];

/// Matches how exercise templates are normalized on disk.
String normalizeExerciseName(String name) => name.trim().toLowerCase();
