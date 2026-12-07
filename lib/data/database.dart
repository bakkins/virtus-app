import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:virtus_app/data/local_owner.dart';

part 'database.g.dart';

@TableIndex(
  name: 'idx_workouts_owner_status_date',
  columns: {#ownerId, #status, #date},
)
@TableIndex(name: 'idx_workouts_status_date', columns: {#status, #date})
class Workouts extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text().withDefault(const Constant(localOwnerId))();
  TextColumn get name => text()();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  TextColumn get visibility => text().withDefault(const Constant('private'))();
  BoolColumn get showDetails => boolean().withDefault(const Constant(true))();
  RealColumn get bodyweight => real().nullable()();
  IntColumn get schemaVersion => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_exercise_templates_owner_name',
  columns: {#ownerId, #normalizedName},
  unique: true,
)
class ExerciseTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text().withDefault(const Constant(localOwnerId))();
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  TextColumn get category => text().nullable()();
  TextColumn get exerciseType =>
      text().withDefault(const Constant('weighted'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_exercises_workout', columns: {#workoutId})
class Exercises extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId =>
      text().references(Workouts, #id, onDelete: KeyAction.cascade)();
  TextColumn get templateId => text().nullable().references(
    ExerciseTemplates,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_workout_sets_exercise', columns: {#exerciseId})
class WorkoutSets extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId =>
      text().references(Exercises, #id, onDelete: KeyAction.cascade)();
  RealColumn get weight => real()();
  IntColumn get reps => integer()();
  IntColumn get rir => integer()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@TableIndex(name: 'idx_routines_owner', columns: {#ownerId})
class Routines extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text().withDefault(const Constant(localOwnerId))();
  TextColumn get name => text()();
  TextColumn get visibility => text().withDefault(const Constant('private'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_routine_exercises_routine', columns: {#routineId})
class RoutineExercises extends Table {
  TextColumn get id => text()();
  TextColumn get routineId =>
      text().references(Routines, #id, onDelete: KeyAction.cascade)();
  TextColumn get templateId => text().nullable().references(
    ExerciseTemplates,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get name => text()();
  IntColumn get position => integer()();
  IntColumn get setCount => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(
  name: 'idx_exercise_prs_owner_template',
  columns: {#ownerId, #templateId},
)
class ExercisePrs extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text().withDefault(const Constant(localOwnerId))();
  TextColumn get templateId =>
      text().references(ExerciseTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get repCount => integer()();
  RealColumn get weight => real()();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get updatedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Workouts,
    ExerciseTemplates,
    Exercises,
    WorkoutSets,
    AppSettings,
    Routines,
    RoutineExercises,
    ExercisePrs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// On-disk database name. The development reset helper deletes this file.
  static const databaseName = 'virtus_db';

  @override
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(appSettings);
      }
      if (from < 3) {
        await m.createTable(routines);
        await m.createTable(routineExercises);
      }
      if (from < 4) {
        await m.createTable(exercisePrs);
      }
      if (from < 5) {
        await m.addColumn(workouts, workouts.visibility);
        await m.addColumn(workouts, workouts.showDetails);
      }
      if (from < 6) {
        await m.addColumn(workouts, workouts.ownerId);
        await m.addColumn(routines, routines.ownerId);
        await m.addColumn(exerciseTemplates, exerciseTemplates.ownerId);
        await m.addColumn(exercisePrs, exercisePrs.ownerId);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_workouts_owner_status_date '
          'ON workouts (owner_id, status, date)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_routines_owner '
          'ON routines (owner_id)',
        );
        await customStatement(
          'DROP INDEX IF EXISTS idx_exercise_templates_name',
        );
        await customStatement(
          'CREATE UNIQUE INDEX IF NOT EXISTS '
          'idx_exercise_templates_owner_name '
          'ON exercise_templates (owner_id, normalized_name)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_exercise_prs_owner_template '
          'ON exercise_prs (owner_id, template_id)',
        );
        await customStatement(
          "UPDATE app_settings SET key = 'user_profile:$localOwnerId' "
          "WHERE key = 'user_profile'",
        );
        await customStatement(
          "UPDATE app_settings SET key = 'weekly_workouts_goal:$localOwnerId' "
          "WHERE key = 'weekly_workouts_goal'",
        );
        await customStatement(
          "UPDATE app_settings SET key = 'last_sync_at:$localOwnerId' "
          "WHERE key = 'last_sync_at'",
        );
      }
      if (from < 7) {
        await m.addColumn(exercisePrs, exercisePrs.updatedAt);
        await m.addColumn(exercisePrs, exercisePrs.deletedAt);
        await customStatement('UPDATE exercise_prs SET updated_at = date');
      }
      if (from < 8) {
        await m.addColumn(routines, routines.visibility);
      }
      if (from < 9) {
        await m.addColumn(workouts, workouts.bodyweight);
        await m.addColumn(exerciseTemplates, exerciseTemplates.exerciseType);
      }
      if (from >= 4 && from < 10) {
        // The old manual-PR rep target was removed. Older databases created
        // the column in schema 4; fresh databases never create it. Some test
        // and legacy databases may not have it, so check first.
        final columns = await customSelect(
          'PRAGMA table_info(exercise_templates)',
        ).get();
        final hasColumn = columns.any(
          (row) => row.read<String>('name') == 'pr_rep_count',
        );
        if (hasColumn) {
          await customStatement(
            'ALTER TABLE exercise_templates DROP COLUMN pr_rep_count',
          );
        }
      }
    },
  );

  /// Moves rows created while signed out into [ownerId]'s local bucket.
  ///
  /// Called once when an account signs in. Existing rows owned by another
  /// account are never touched.
  Future<void> claimLocalData(String ownerId) async {
    if (ownerId == localOwnerId) return;

    await transaction(() async {
      await (update(workouts)..where((w) => w.ownerId.equals(localOwnerId)))
          .write(WorkoutsCompanion(ownerId: Value(ownerId)));
      await (update(routines)..where((r) => r.ownerId.equals(localOwnerId)))
          .write(RoutinesCompanion(ownerId: Value(ownerId)));
      await (update(exercisePrs)..where((p) => p.ownerId.equals(localOwnerId)))
          .write(ExercisePrsCompanion(ownerId: Value(ownerId)));

      // Templates have a unique name per owner, so skip local templates that
      // would collide with one the account already has.
      final existingRows = await (select(
        exerciseTemplates,
      )..where((t) => t.ownerId.equals(ownerId))).get();
      final existingNames = existingRows.map((t) => t.normalizedName).toSet();
      final localTemplates = await (select(
        exerciseTemplates,
      )..where((t) => t.ownerId.equals(localOwnerId))).get();
      for (final template in localTemplates) {
        if (existingNames.contains(template.normalizedName)) continue;
        await (update(exerciseTemplates)
              ..where((t) => t.id.equals(template.id)))
            .write(ExerciseTemplatesCompanion(ownerId: Value(ownerId)));
      }

      for (final key in const [
        'user_profile',
        'weekly_workouts_goal',
        'last_sync_at',
      ]) {
        final localKey = '$key:$localOwnerId';
        final row = await (select(
          appSettings,
        )..where((s) => s.key.equals(localKey))).getSingleOrNull();
        if (row == null) continue;

        await into(appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: '$key:$ownerId', value: row.value),
        );
        await (delete(appSettings)..where((s) => s.key.equals(localKey))).go();
      }
    });
  }

  /// Permanently removes all local rows owned by [ownerId].
  ///
  /// Used when the user clears local data or deletes their account.
  Future<void> deleteOwnerData(String ownerId) async {
    await transaction(() async {
      await (delete(workouts)..where((w) => w.ownerId.equals(ownerId))).go();
      await (delete(routines)..where((r) => r.ownerId.equals(ownerId))).go();
      await (delete(
        exerciseTemplates,
      )..where((t) => t.ownerId.equals(ownerId))).go();
      await (delete(exercisePrs)..where((p) => p.ownerId.equals(ownerId))).go();
      await (delete(appSettings)..where((s) => s.key.like('%:$ownerId'))).go();
    });
  }

  static QueryExecutor _open() => driftDatabase(
    name: databaseName,
    native: DriftNativeOptions(
      setup: (db) {
        db.execute('PRAGMA foreign_keys = ON');
      },
    ),
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.dart.js'),
    ),
  );
}
