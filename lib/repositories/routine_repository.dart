import 'package:drift/drift.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/routine.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/repositories/template_resolver.dart';

abstract class RoutineRepository {
  Future<List<Routine>> loadRoutines();
  Future<void> saveRoutine(Routine routine);
  Future<void> deleteRoutine(String id);

  /// Loads every routine for the current account, including tombstones.
  Future<List<Routine>> loadRoutinesForSync();

  /// Applies a remote routine and replaces its exercise list.
  Future<void> replaceSyncedRoutine(Routine routine);
}

class DriftRoutineRepository implements RoutineRepository {
  DriftRoutineRepository(this._db, {this.account});

  final db.AppDatabase _db;
  final LocalAccountScope? account;

  String get _owner => account?.ownerId ?? localOwnerId;

  @override
  Future<List<Routine>> loadRoutines() async {
    final rows =
        await (_db.select(_db.routines)
              ..where((r) => r.ownerId.equals(_owner) & r.deletedAt.isNull())
              ..orderBy([(r) => OrderingTerm.asc(r.name)]))
            .get();

    return Future.wait(rows.map(_hydrate));
  }

  @override
  Future<void> saveRoutine(Routine routine) async {
    final name = routine.name.trim();
    if (name.isEmpty) return;

    await _db.transaction(() async {
      await _writeRoutine(routine);
    });
  }

  @override
  Future<void> deleteRoutine(String id) async {
    final now = DateTime.now();
    await (_db.update(
      _db.routines,
    )..where((r) => r.id.equals(id) & r.ownerId.equals(_owner))).write(
      db.RoutinesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<List<Routine>> loadRoutinesForSync() async {
    final rows = await (_db.select(
      _db.routines,
    )..where((r) => r.ownerId.equals(_owner))).get();

    return Future.wait(rows.map(_hydrate));
  }

  @override
  Future<void> replaceSyncedRoutine(Routine routine) async {
    await _db.transaction(() async {
      await _writeRoutine(routine, restoreDeletedTemplates: false);
    });
  }

  Future<void> _writeRoutine(
    Routine routine, {
    bool restoreDeletedTemplates = true,
  }) async {
    final name = routine.name.trim();
    if (name.isEmpty) return;

    final existing =
        await (_db.select(
              _db.routines,
            )..where((r) => r.id.equals(routine.id) & r.ownerId.equals(_owner)))
            .getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.routines)
          .insert(
            db.RoutinesCompanion.insert(
              id: routine.id,
              ownerId: Value(_owner),
              name: name,
              visibility: Value(routine.visibility.value),
              createdAt: routine.createdAt,
              updatedAt: routine.updatedAt,
              deletedAt: Value(routine.deletedAt),
            ),
          );
    } else {
      await (_db.update(_db.routines)
            ..where((r) => r.id.equals(routine.id) & r.ownerId.equals(_owner)))
          .write(
            db.RoutinesCompanion(
              name: Value(name),
              visibility: Value(routine.visibility.value),
              updatedAt: Value(routine.updatedAt),
              deletedAt: Value(routine.deletedAt),
            ),
          );
    }

    await (_db.delete(
      _db.routineExercises,
    )..where((e) => e.routineId.equals(routine.id))).go();

    if (routine.deletedAt != null) return;

    for (var i = 0; i < routine.exercises.length; i++) {
      final exercise = routine.exercises[i];
      await _db
          .into(_db.routineExercises)
          .insert(
            db.RoutineExercisesCompanion.insert(
              id: exercise.id,
              routineId: routine.id,
              templateId: Value(
                await _resolveTemplateId(
                  exercise,
                  restoreDeleted: restoreDeletedTemplates,
                ),
              ),
              name: exercise.name,
              position: i,
              setCount: Value(exercise.setCount < 1 ? 1 : exercise.setCount),
            ),
          );
    }
  }

  Future<String?> _resolveTemplateId(
    RoutineExercise exercise, {
    bool restoreDeleted = true,
  }) async {
    if (exercise.templateId != null) return exercise.templateId;

    final name = exercise.name.trim();
    if (name.isEmpty) return null;

    return resolveExerciseTemplate(
      _db,
      ownerId: _owner,
      name: name,
      exerciseType: exercise.exerciseType,
      restoreDeleted: restoreDeleted,
    );
  }

  Future<Routine> _hydrate(db.Routine row) async {
    final exerciseRows =
        await (_db.select(_db.routineExercises)
              ..where((e) => e.routineId.equals(row.id))
              ..orderBy([(e) => OrderingTerm.asc(e.position)]))
            .get();

    final templateIds = exerciseRows
        .map((e) => e.templateId)
        .whereType<String>()
        .toSet();
    final templates = templateIds.isEmpty
        ? const <db.ExerciseTemplate>[]
        : await (_db.select(
            _db.exerciseTemplates,
          )..where((t) => t.id.isIn(templateIds))).get();
    final types = {
      for (final template in templates)
        template.id: ExerciseType.fromValue(template.exerciseType),
    };

    return Routine(
      id: row.id,
      name: row.name,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
      visibility: ContentVisibility.fromValue(row.visibility),
      exercises: exerciseRows
          .map(
            (e) => RoutineExercise(
              id: e.id,
              name: e.name,
              setCount: e.setCount,
              templateId: e.templateId,
              exerciseType: types[e.templateId],
            ),
          )
          .toList(),
    );
  }
}
