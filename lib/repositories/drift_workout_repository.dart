import 'package:drift/drift.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/visibility.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/template_resolver.dart';
import 'package:virtus_app/repositories/workout_repository.dart';

class DriftWorkoutRepository implements WorkoutRepository {
  DriftWorkoutRepository(this._db, {this.account});

  final db.AppDatabase _db;
  final LocalAccountScope? account;

  String get _owner => account?.ownerId ?? localOwnerId;

  static const _draft = 'draft';
  static const _completed = 'completed';

  @override
  Future<Workout?> loadCurrent() async {
    final row =
        await (_db.select(_db.workouts)..where(
              (w) =>
                  w.ownerId.equals(_owner) &
                  w.status.equals(_draft) &
                  w.deletedAt.isNull(),
            ))
            .getSingleOrNull();

    if (row == null) return null;
    return _hydrate(row);
  }

  @override
  Future<void> saveCurrent(Workout workout) async {
    await _db.transaction(() async {
      final otherDrafts =
          await (_db.select(_db.workouts)..where(
                (w) =>
                    w.ownerId.equals(_owner) &
                    w.status.equals(_draft) &
                    w.id.isNotValue(workout.id),
              ))
              .get();

      for (final draft in otherDrafts) {
        await (_db.delete(
          _db.workouts,
        )..where((w) => w.id.equals(draft.id))).go();
      }

      await _upsertTree(workout, status: _draft);
    });
  }

  /// Saves the workout in place, updating existing exercises/sets and deleting
  /// only the rows that were removed. This avoids rebuilding the whole draft
  /// on every auto-save.
  Future<void> _upsertTree(Workout workout, {required String status}) async {
    await _db
        .into(_db.workouts)
        .insertOnConflictUpdate(
          db.WorkoutsCompanion.insert(
            id: workout.id,
            ownerId: Value(_owner),
            name: workout.name,
            date: workout.date,
            createdAt: workout.createdAt,
            updatedAt: workout.updatedAt,
            deletedAt: Value(workout.deletedAt),
            status: Value(status),
            visibility: Value(workout.visibility.value),
            showDetails: Value(workout.showDetails),
            bodyweight: Value(workout.bodyweight),
          ),
        );

    final exerciseIds = {for (final exercise in workout.exercises) exercise.id};
    if (exerciseIds.isEmpty) {
      await (_db.delete(
        _db.exercises,
      )..where((e) => e.workoutId.equals(workout.id))).go();
      return;
    }

    await (_db.delete(_db.exercises)..where(
          (e) => e.workoutId.equals(workout.id) & e.id.isNotIn(exerciseIds),
        ))
        .go();

    final existingSets = await (_db.select(
      _db.workoutSets,
    )..where((s) => s.exerciseId.isIn(exerciseIds))).get();
    final setIds = {
      for (final exercise in workout.exercises)
        for (final set in exercise.sets) set.id,
    };
    final staleSetIds = existingSets
        .where((set) => !setIds.contains(set.id))
        .map((set) => set.id)
        .toList();
    if (staleSetIds.isNotEmpty) {
      await (_db.delete(
        _db.workoutSets,
      )..where((s) => s.id.isIn(staleSetIds))).go();
    }

    for (var i = 0; i < workout.exercises.length; i++) {
      final exercise = workout.exercises[i];
      final templateId = await _resolveTemplateId(exercise.name);

      await _db
          .into(_db.exercises)
          .insertOnConflictUpdate(
            db.ExercisesCompanion.insert(
              id: exercise.id,
              workoutId: workout.id,
              templateId: Value(templateId),
              name: exercise.name,
              position: i,
            ),
          );

      for (var j = 0; j < exercise.sets.length; j++) {
        final set = exercise.sets[j];
        await _db
            .into(_db.workoutSets)
            .insertOnConflictUpdate(
              db.WorkoutSetsCompanion.insert(
                id: set.id,
                exerciseId: exercise.id,
                weight: set.weight,
                reps: set.reps,
                rir: set.rir,
                position: j,
              ),
            );
      }
    }
  }

  @override
  Future<void> saveWorkout(Workout workout) async {
    await _db.transaction(() async {
      final updated =
          await (_db.update(_db.workouts)..where(
                (w) => w.id.equals(workout.id) & w.ownerId.equals(_owner),
              ))
              .write(
                db.WorkoutsCompanion(
                  status: const Value(_completed),
                  bodyweight: Value(workout.bodyweight),
                  updatedAt: Value(DateTime.now()),
                ),
              );

      if (updated == 0) {
        await _insertTree(workout, status: _completed);
      }
    });
  }

  @override
  Future<List<Workout>> loadHistory() async {
    final rows =
        await (_db.select(_db.workouts)
              ..where(
                (w) =>
                    w.ownerId.equals(_owner) &
                    w.status.equals(_completed) &
                    w.deletedAt.isNull(),
              )
              ..orderBy([(w) => OrderingTerm.desc(w.date)]))
            .get();

    return _hydrateMany(rows);
  }

  @override
  Future<List<Workout>> loadCompletedForSync() async {
    final rows =
        await (_db.select(_db.workouts)
              ..where(
                (w) => w.ownerId.equals(_owner) & w.status.equals(_completed),
              )
              ..orderBy([(w) => OrderingTerm.asc(w.updatedAt)]))
            .get();

    return _hydrateMany(rows);
  }

  @override
  Future<void> replaceSyncedWorkout(Workout workout) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.exercises,
      )..where((e) => e.workoutId.equals(workout.id))).go();
      await (_db.delete(
        _db.workouts,
      )..where((w) => w.id.equals(workout.id))).go();
      await _insertTree(
        workout,
        status: _completed,
        deletedAt: workout.deletedAt,
        restoreDeletedTemplates: false,
      );
    });
  }

  @override
  Future<void> updateWorkoutSharing(
    String id, {
    required ContentVisibility visibility,
    required bool showDetails,
  }) async {
    await (_db.update(
      _db.workouts,
    )..where((w) => w.id.equals(id) & w.ownerId.equals(_owner))).write(
      db.WorkoutsCompanion(
        visibility: Value(visibility.value),
        showDetails: Value(showDetails),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> deleteWorkout(String id) async {
    final now = DateTime.now();
    await (_db.update(
      _db.workouts,
    )..where((w) => w.id.equals(id) & w.ownerId.equals(_owner))).write(
      db.WorkoutsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> _insertTree(
    Workout workout, {
    required String status,
    DateTime? deletedAt,
    bool restoreDeletedTemplates = true,
  }) async {
    await _db
        .into(_db.workouts)
        .insert(
          db.WorkoutsCompanion.insert(
            id: workout.id,
            ownerId: Value(_owner),
            name: workout.name,
            date: workout.date,
            createdAt: workout.createdAt,
            updatedAt: workout.updatedAt,
            deletedAt: Value(deletedAt),
            status: Value(status),
            visibility: Value(workout.visibility.value),
            showDetails: Value(workout.showDetails),
            bodyweight: Value(workout.bodyweight),
          ),
        );

    for (var i = 0; i < workout.exercises.length; i++) {
      final exercise = workout.exercises[i];
      final templateId = await _resolveTemplateId(
        exercise.name,
        restoreDeleted: restoreDeletedTemplates,
      );

      await _db
          .into(_db.exercises)
          .insert(
            db.ExercisesCompanion.insert(
              id: exercise.id,
              workoutId: workout.id,
              templateId: Value(templateId),
              name: exercise.name,
              position: i,
            ),
          );

      for (var j = 0; j < exercise.sets.length; j++) {
        final set = exercise.sets[j];
        await _db
            .into(_db.workoutSets)
            .insert(
              db.WorkoutSetsCompanion.insert(
                id: set.id,
                exerciseId: exercise.id,
                weight: set.weight,
                reps: set.reps,
                rir: set.rir,
                position: j,
              ),
            );
      }
    }
  }

  Future<String> _resolveTemplateId(String name, {bool restoreDeleted = true}) {
    return resolveExerciseTemplate(
      _db,
      ownerId: _owner,
      name: name,
      restoreDeleted: restoreDeleted,
    );
  }

  Future<Workout> _hydrate(db.Workout row) async {
    final workouts = await _hydrateMany([row]);
    return workouts.single;
  }

  Future<List<Workout>> _hydrateMany(List<db.Workout> rows) async {
    if (rows.isEmpty) return const [];

    final workoutIds = {for (final row in rows) row.id};
    final exerciseRows =
        await (_db.select(_db.exercises)
              ..where((e) => e.workoutId.isIn(workoutIds))
              ..orderBy([
                (e) => OrderingTerm.asc(e.workoutId),
                (e) => OrderingTerm.asc(e.position),
              ]))
            .get();

    final exerciseIds = {for (final exercise in exerciseRows) exercise.id};
    final setRows = exerciseIds.isEmpty
        ? const <db.WorkoutSet>[]
        : await (_db.select(_db.workoutSets)
                ..where((s) => s.exerciseId.isIn(exerciseIds))
                ..orderBy([
                  (s) => OrderingTerm.asc(s.exerciseId),
                  (s) => OrderingTerm.asc(s.position),
                ]))
              .get();

    final templateIds = {
      for (final exercise in exerciseRows)
        if (exercise.templateId != null) exercise.templateId!,
    };
    final templates = templateIds.isEmpty
        ? const <db.ExerciseTemplate>[]
        : await (_db.select(
            _db.exerciseTemplates,
          )..where((t) => t.id.isIn(templateIds))).get();
    final templateTypes = {
      for (final template in templates)
        template.id: ExerciseType.fromValue(template.exerciseType),
    };

    final setsByExercise = <String, List<WorkoutSet>>{};
    for (final set in setRows) {
      setsByExercise
          .putIfAbsent(set.exerciseId, () => [])
          .add(
            WorkoutSet(
              id: set.id,
              weight: set.weight,
              reps: set.reps,
              rir: set.rir,
            ),
          );
    }

    final exercisesByWorkout = <String, List<Exercise>>{};
    for (final exercise in exerciseRows) {
      exercisesByWorkout
          .putIfAbsent(exercise.workoutId, () => [])
          .add(
            Exercise(
              id: exercise.id,
              name: exercise.name,
              exerciseType:
                  templateTypes[exercise.templateId] ?? ExerciseType.weighted,
              sets: setsByExercise[exercise.id] ?? const [],
            ),
          );
    }

    return [
      for (final row in rows)
        Workout(
          id: row.id,
          name: row.name,
          date: row.date,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
          deletedAt: row.deletedAt,
          visibility: ContentVisibility.fromValue(row.visibility),
          showDetails: row.showDetails,
          bodyweight: row.bodyweight,
          exercises: exercisesByWorkout[row.id] ?? <Exercise>[],
        ),
    ];
  }
}
