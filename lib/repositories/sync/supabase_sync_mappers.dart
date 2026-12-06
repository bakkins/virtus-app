import 'package:uuid/uuid.dart';
import 'package:virtus_app/models/exercise_template.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/statistics.dart';

Map<String, Object?> templateRow(
  String userId,
  ExerciseTemplate template,
  Map<String, dynamic>? remote,
) {
  final localCategory = template.category?.trim();
  final remoteCategory = stringOrNull(remote?['category']);
  return {
    'user_id': userId,
    'normalized_name': template.normalizedName,
    'name': template.name,
    'category': localCategory == null || localCategory.isEmpty
        ? remoteCategory
        : localCategory,
    'exercise_type': template.exerciseType.value,
    'created_at': template.createdAt.toUtc().toIso8601String(),
    'updated_at': template.updatedAt.toUtc().toIso8601String(),
    'deleted_at': template.deletedAt?.toUtc().toIso8601String(),
  };
}

ExerciseTemplate templateFromRow(
  Map<String, dynamic> row,
  ExerciseTemplate? local,
) {
  final createdAt = parseDate(row['created_at']) ?? DateTime.now().toUtc();
  final deletedAt = parseDate(row['deleted_at']);
  final remoteCategory = stringOrNull(row['category']);
  return ExerciseTemplate(
    id: local?.id ?? const Uuid().v4(),
    name: row['name'] as String? ?? row['normalized_name'] as String,
    normalizedName: row['normalized_name'] as String,
    category: deletedAt == null
        ? remoteCategory ?? local?.category
        : remoteCategory,
    exerciseType: ExerciseType.fromValue(row['exercise_type']),
    createdAt: createdAt,
    updatedAt: parseDate(row['updated_at']) ?? createdAt,
    deletedAt: deletedAt,
  );
}

ManualPrSyncRecord manualPrFromRow(Map<String, dynamic> row) {
  final date = parseDate(row['date']) ?? DateTime.now().toUtc();
  return ManualPrSyncRecord(
    id: row['id'] as String,
    exerciseName: row['exercise_name'] as String,
    normalizedName: row['normalized_name'] as String,
    repCount: (row['rep_count'] as num).toInt(),
    weight: (row['weight'] as num).toDouble(),
    date: date,
    updatedAt: parseDate(row['updated_at']) ?? date,
    deletedAt: parseDate(row['deleted_at']),
  );
}

Map<String, Object?> personalRecordRow(
  String userId,
  PersonalRecord record,
  String updatedAt,
) => {
  'user_id': userId,
  'normalized_name': record.exerciseName.trim().toLowerCase(),
  'exercise_name': record.exerciseName,
  'set_count': record.setCount,
  'best_weight': record.bestWeight.weight,
  'best_weight_reps': record.bestWeight.reps,
  'best_e1rm': record.bestEstimatedOneRm.estimatedOneRm,
  'best_e1rm_weight': record.bestEstimatedOneRm.weight,
  'best_e1rm_reps': record.bestEstimatedOneRm.reps,
  'best_volume': record.bestVolume.volume,
  'best_volume_weight': record.bestVolume.weight,
  'best_volume_reps': record.bestVolume.reps,
  'best_reps': record.bestReps.reps,
  'best_reps_weight': record.bestReps.weight,
  'updated_at': updatedAt,
};

bool isLocalNewer(DateTime localUpdatedAt, Map<String, dynamic> remote) {
  final remoteUpdatedAt = parseDate(remote['updated_at']);
  if (remoteUpdatedAt == null) return true;
  return localUpdatedAt.toUtc().isAfter(remoteUpdatedAt.toUtc());
}

bool isRemoteNewer(Map<String, dynamic> remote, DateTime localUpdatedAt) {
  final remoteUpdatedAt = parseDate(remote['updated_at']);
  if (remoteUpdatedAt == null) return false;
  return remoteUpdatedAt.toUtc().isAfter(localUpdatedAt.toUtc());
}

String? stringOrNull(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? parseDate(Object? value) {
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
