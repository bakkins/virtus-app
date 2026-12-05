import 'package:uuid/uuid.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/visibility.dart';

class Workout {
  final String id;
  String name;
  DateTime date;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? deletedAt;
  ContentVisibility visibility;
  bool showDetails;
  double? bodyweight;
  List<Exercise> exercises;

  Workout({
    String? id,
    required this.name,
    required this.date,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
    this.visibility = ContentVisibility.private,
    this.showDetails = true,
    this.bodyweight,
    required this.exercises,
  }) : id = id ?? const Uuid().v4(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  /// All sets currently planned or logged in the draft.
  int get totalSets =>
      exercises.fold(0, (sum, exercise) => sum + exercise.sets.length);

  /// Sets that were actually performed (reps > 0). This is the value used for
  /// completed history and social summaries.
  int get performedSets => exercises.fold(
    0,
    (sum, exercise) => sum + exercise.sets.where((set) => set.reps > 0).length,
  );

  double get totalVolume => exercises.fold(0.0, (sum, exercise) {
    return sum +
        exercise.sets.fold(
          0.0,
          (setSum, set) =>
              setSum +
              exercise.effectiveLoadFor(set.weight, bodyweight) * set.reps,
        );
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'date': date.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'deletedAt': deletedAt?.toIso8601String(),
    'visibility': visibility.value,
    'showDetails': showDetails,
    'bodyweight': bodyweight,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };

  factory Workout.fromJson(Map<String, dynamic> json) => Workout(
    id: json['id'] as String?,
    name: json['name'] as String,
    date: DateTime.parse(json['date'] as String),
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? ''),
    visibility: ContentVisibility.fromValue(json['visibility']),
    showDetails: json['showDetails'] as bool? ?? true,
    bodyweight: (json['bodyweight'] as num?)?.toDouble(),
    exercises: (json['exercises'] as List<dynamic>)
        .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
