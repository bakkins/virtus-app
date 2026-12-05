import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/exercise_type.dart';

/// Finds (or creates) the exercise template for [name].
///
/// Templates are unique per owner by normalized name. When a soft-deleted
/// template is found, it is restored only if [restoreDeleted] is true. Sync
/// pulls pass false so a remote routine or workout cannot resurrect an
/// exercise the user deliberately deleted.
Future<String> resolveExerciseTemplate(
  db.AppDatabase database, {
  required String ownerId,
  required String name,
  String? category,
  ExerciseType? exerciseType,
  String? templateId,
  DateTime? now,
  bool restoreDeleted = true,
}) async {
  final timestamp = now ?? DateTime.now();
  final categoryValue = _categoryOrNull(category);

  if (templateId != null) {
    final row =
        await (database.select(database.exerciseTemplates)..where(
              (t) => t.id.equals(templateId) & t.ownerId.equals(ownerId),
            ))
            .getSingleOrNull();
    if (row != null) {
      await _applyChanges(
        database,
        row: row,
        category: categoryValue,
        exerciseType: exerciseType,
        timestamp: timestamp,
        restoreDeleted: restoreDeleted,
      );
      return row.id;
    }
  }

  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(name, 'name', 'Exercise name cannot be empty');
  }
  final normalized = trimmed.toLowerCase();

  final existing =
      await (database.select(database.exerciseTemplates)..where(
            (t) =>
                t.ownerId.equals(ownerId) & t.normalizedName.equals(normalized),
          ))
          .getSingleOrNull();

  if (existing != null) {
    await _applyChanges(
      database,
      row: existing,
      category: categoryValue,
      exerciseType: exerciseType,
      timestamp: timestamp,
      restoreDeleted: restoreDeleted,
    );
    return existing.id;
  }

  final id = const Uuid().v4();
  await database
      .into(database.exerciseTemplates)
      .insert(
        db.ExerciseTemplatesCompanion.insert(
          id: id,
          ownerId: Value(ownerId),
          name: trimmed,
          normalizedName: normalized,
          category: Value(categoryValue),
          exerciseType: Value((exerciseType ?? ExerciseType.weighted).value),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
  return id;
}

Future<void> _applyChanges(
  db.AppDatabase database, {
  required db.ExerciseTemplate row,
  required String? category,
  required ExerciseType? exerciseType,
  required DateTime timestamp,
  required bool restoreDeleted,
}) async {
  final shouldRestore = restoreDeleted && row.deletedAt != null;
  final shouldUpdateCategory = category != null && row.category != category;
  final shouldUpdateType =
      exerciseType != null && row.exerciseType != exerciseType.value;
  if (!shouldRestore && !shouldUpdateCategory && !shouldUpdateType) return;

  await (database.update(
    database.exerciseTemplates,
  )..where((t) => t.id.equals(row.id))).write(
    db.ExerciseTemplatesCompanion(
      deletedAt: shouldRestore
          ? const Value<DateTime?>(null)
          : const Value.absent(),
      category: shouldUpdateCategory ? Value(category) : const Value.absent(),
      exerciseType: shouldUpdateType
          ? Value(exerciseType.value)
          : const Value.absent(),
      updatedAt: Value(timestamp),
    ),
  );
}

String? _categoryOrNull(String? category) {
  final trimmed = category?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed;
}
