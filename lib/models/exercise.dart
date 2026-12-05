import 'package:uuid/uuid.dart';
import 'package:virtus_app/models/exercise_type.dart';

import 'workout_set.dart';

class Exercise {
  final String id;
  String name;
  ExerciseType exerciseType;
  List<WorkoutSet> sets;

  Exercise({
    String? id,
    required this.name,
    this.exerciseType = ExerciseType.weighted,
    required this.sets,
  }) : id = id ?? const Uuid().v4();

  double effectiveLoadFor(double weight, double? bodyweight) => effectiveWeight(
    type: exerciseType,
    weight: weight,
    bodyweight: bodyweight,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'exerciseType': exerciseType.value,
    'sets': sets.map((s) => s.toJson()).toList(),
  };

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
    id: json['id'] as String?,
    name: json['name'] as String,
    exerciseType: ExerciseType.fromValue(json['exerciseType']),
    sets: (json['sets'] as List<dynamic>)
        .map((s) => WorkoutSet.fromJson(s as Map<String, dynamic>))
        .toList(),
  );
}
