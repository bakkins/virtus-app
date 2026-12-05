import 'package:virtus_app/models/exercise_type.dart';

/// A saved exercise, including its sync timestamps and tombstone.
class ExerciseTemplate {
  const ExerciseTemplate({
    required this.id,
    required this.name,
    required this.normalizedName,
    this.category,
    this.exerciseType = ExerciseType.weighted,
    this.prRepCount,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String normalizedName;
  final String? category;
  final ExerciseType exerciseType;
  final int? prRepCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

/// A manual personal record in the shape needed for account sync.
class ManualPrSyncRecord {
  const ManualPrSyncRecord({
    required this.id,
    required this.exerciseName,
    required this.normalizedName,
    required this.repCount,
    required this.weight,
    required this.date,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String exerciseName;
  final String normalizedName;
  final int repCount;
  final double weight;
  final DateTime date;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}
