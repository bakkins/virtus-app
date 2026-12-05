import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:virtus_app/data/database.dart' hide ExerciseTemplate;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/exercise_template.dart'
    show ExerciseTemplate, ManualPrSyncRecord;
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/repositories/template_resolver.dart';

class SavedExercise {
  const SavedExercise({
    required this.id,
    required this.name,
    required this.muscleGroup,
    this.exerciseType = ExerciseType.weighted,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final ExerciseType exerciseType;
}

class SetProgress {
  const SetProgress({
    required this.date,
    required this.workoutName,
    required this.exerciseName,
    required this.weight,
    required this.reps,
    required this.rir,
  });

  final DateTime date;
  final String workoutName;
  final String exerciseName;
  final double weight;
  final int reps;
  final int rir;

  double get volume => weight * reps;
  double get estimatedOneRm => weight * (1 + reps / 30.0);
}

class SetHint {
  const SetHint({required this.weight, required this.reps, required this.rir});

  final double weight;
  final int reps;
  final int rir;
}

class LastSession {
  const LastSession({
    required this.date,
    required this.workoutName,
    required this.sets,
  });

  final DateTime date;
  final String workoutName;
  final List<SetHint> sets;
}

class WeeklyVolume {
  const WeeklyVolume({required this.weekStart, required this.volume});

  final DateTime weekStart;
  final double volume;
}

class WeeklyActivity {
  const WeeklyActivity({
    required this.weekStart,
    required this.workouts,
    required this.volume,
  });

  final DateTime weekStart;
  final int workouts;
  final double volume;
}

class ManualPr {
  const ManualPr({
    required this.id,
    required this.templateId,
    required this.repCount,
    required this.weight,
    required this.date,
  });

  final String id;
  final String templateId;
  final int repCount;
  final double weight;
  final DateTime date;
}

class PersonalRecord {
  const PersonalRecord({
    required this.templateId,
    required this.exerciseName,
    required this.setCount,
    required this.bestWeight,
    required this.bestEstimatedOneRm,
    required this.bestVolume,
    required this.bestReps,
    this.manualPr,
  });

  final String templateId;
  final String exerciseName;
  final int setCount;
  final SetProgress bestWeight;
  final SetProgress bestEstimatedOneRm;
  final SetProgress bestVolume;
  final SetProgress bestReps;
  final ManualPr? manualPr;
}

abstract class StatisticsRepository {
  Future<List<SavedExercise>> savedExercises();
  Future<void> ensureTemplate({
    required String name,
    required String muscleGroup,
    ExerciseType exerciseType = ExerciseType.weighted,
    bool restoreDeleted = true,
  });
  Future<void> deleteTemplate(String id);
  Future<List<SetProgress>> exerciseHistory(String templateId);
  Future<LastSession?> lastSessionForExercise(String templateId);
  Future<List<WeeklyVolume>> weeklyVolume({int weeks = 12});
  Future<List<WeeklyActivity>> weeklyActivity({int weeks = 12});
  Future<StatisticsOverview> statisticsOverview();
  Future<List<PersonalRecord>> personalRecords();
  Future<int> exercisePrRepCount(String templateId);
  Future<void> setExercisePrRepCount(String templateId, int repCount);
  Future<List<ManualPr>> manualPrs(String templateId);
  Future<ManualPr> addManualPr({
    required String templateId,
    required int repCount,
    required double weight,
  });
  Future<void> deleteManualPr(String id);
  Future<int> workoutsThisWeek();
  Future<double> volumeThisWeek();

  /// Loads every template for the current account, including tombstones.
  Future<List<ExerciseTemplate>> loadTemplatesForSync();

  /// Applies a remote template row, merging by normalized exercise name.
  Future<void> replaceSyncedTemplate(ExerciseTemplate template);

  /// Loads every manual PR for the current account, including tombstones.
  Future<List<ManualPrSyncRecord>> loadManualPrsForSync();

  /// Applies a remote manual PR row.
  Future<void> replaceSyncedManualPr(ManualPrSyncRecord pr);
}

class DriftStatisticsRepository implements StatisticsRepository {
  DriftStatisticsRepository(this._db, {this.account});

  final AppDatabase _db;
  final LocalAccountScope? account;

  String get _owner => account?.ownerId ?? localOwnerId;

  @override
  Future<List<SavedExercise>> savedExercises() async {
    final rows =
        await (_db.select(_db.exerciseTemplates)
              ..where((t) => t.ownerId.equals(_owner) & t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.name)]))
            .get();

    final items = rows
        .map(
          (r) => SavedExercise(
            id: r.id,
            name: r.name,
            muscleGroup: r.category ?? 'Custom',
            exerciseType: ExerciseType.fromValue(r.exerciseType),
          ),
        )
        .toList();

    items.sort((a, b) {
      final group = a.muscleGroup.compareTo(b.muscleGroup);
      return group != 0 ? group : a.name.compareTo(b.name);
    });
    return items;
  }

  @override
  Future<void> ensureTemplate({
    required String name,
    required String muscleGroup,
    ExerciseType exerciseType = ExerciseType.weighted,
    bool restoreDeleted = true,
  }) async {
    await resolveExerciseTemplate(
      _db,
      ownerId: _owner,
      name: name,
      category: muscleGroup,
      exerciseType: exerciseType,
      restoreDeleted: restoreDeleted,
    );
  }

  @override
  Future<void> deleteTemplate(String id) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.update(
        _db.exerciseTemplates,
      )..where((t) => t.id.equals(id) & t.ownerId.equals(_owner))).write(
        ExerciseTemplatesCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      await (_db.update(_db.exercisePrs)
            ..where((p) => p.templateId.equals(id) & p.ownerId.equals(_owner)))
          .write(
            ExercisePrsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
          );
    });
  }

  @override
  Future<List<SetProgress>> exerciseHistory(String templateId) async {
    final query =
        _db.select(_db.workoutSets).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
            ),
            innerJoin(
              _db.workouts,
              _db.workouts.id.equalsExp(_db.exercises.workoutId),
            ),
          ])
          ..where(
            _db.exercises.templateId.equals(templateId) &
                _db.workouts.ownerId.equals(_owner) &
                _db.workouts.deletedAt.isNull() &
                _db.workouts.status.equals('completed'),
          )
          ..orderBy([OrderingTerm.desc(_db.workouts.date)]);

    final rows = await query.get();

    return rows.map((row) {
      final set = row.readTable(_db.workoutSets);
      final exercise = row.readTable(_db.exercises);
      final workout = row.readTable(_db.workouts);

      return SetProgress(
        date: workout.date,
        workoutName: workout.name,
        exerciseName: exercise.name,
        weight: set.weight,
        reps: set.reps,
        rir: set.rir,
      );
    }).toList();
  }

  @override
  Future<LastSession?> lastSessionForExercise(String templateId) async {
    final query =
        _db.select(_db.workoutSets).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
            ),
            innerJoin(
              _db.workouts,
              _db.workouts.id.equalsExp(_db.exercises.workoutId),
            ),
          ])
          ..where(
            _db.exercises.templateId.equals(templateId) &
                _db.workouts.ownerId.equals(_owner) &
                _db.workouts.deletedAt.isNull() &
                _db.workouts.status.equals('completed'),
          )
          ..orderBy([
            OrderingTerm.desc(_db.workouts.date),
            OrderingTerm.desc(_db.workouts.id),
            OrderingTerm.asc(_db.exercises.position),
            OrderingTerm.asc(_db.workoutSets.position),
          ]);

    final rows = await query.get();
    if (rows.isEmpty) return null;

    final latestWorkout = rows.first.readTable(_db.workouts);
    final latestExercise = rows.first.readTable(_db.exercises);
    final latest = rows
        .where(
          (row) =>
              row.readTable(_db.workouts).id == latestWorkout.id &&
              row.readTable(_db.exercises).id == latestExercise.id,
        )
        .map(
          (row) => SetHint(
            weight: row.readTable(_db.workoutSets).weight,
            reps: row.readTable(_db.workoutSets).reps,
            rir: row.readTable(_db.workoutSets).rir,
          ),
        )
        .toList();

    return LastSession(
      date: latestWorkout.date,
      workoutName: latestWorkout.name,
      sets: latest,
    );
  }

  @override
  Future<List<WeeklyVolume>> weeklyVolume({int weeks = 12}) async {
    final query =
        _db.select(_db.workoutSets).join([
          innerJoin(
            _db.exercises,
            _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
          ),
          innerJoin(
            _db.workouts,
            _db.workouts.id.equalsExp(_db.exercises.workoutId),
          ),
        ])..where(
          _db.workouts.ownerId.equals(_owner) &
              _db.workouts.deletedAt.isNull() &
              _db.workouts.status.equals('completed'),
        );

    final rows = await query.get();
    final totals = <DateTime, double>{};

    for (final row in rows) {
      final set = row.readTable(_db.workoutSets);
      final workout = row.readTable(_db.workouts);
      final weekStart = _startOfWeek(workout.date);
      totals[weekStart] = (totals[weekStart] ?? 0) + set.weight * set.reps;
    }

    final cutoff = _startOfWeek(
      DateTime.now(),
    ).subtract(Duration(days: 7 * (weeks - 1)));

    return totals.entries
        .where((entry) => !entry.key.isBefore(cutoff))
        .map((entry) => WeeklyVolume(weekStart: entry.key, volume: entry.value))
        .toList()
      ..sort((a, b) => b.weekStart.compareTo(a.weekStart));
  }

  @override
  Future<List<WeeklyActivity>> weeklyActivity({int weeks = 12}) async {
    final count = weeks < 1 ? 1 : weeks;
    final currentWeek = _startOfWeek(DateTime.now());
    final cutoff = currentWeek.subtract(Duration(days: 7 * (count - 1)));

    final workoutRows =
        await (_db.select(_db.workouts)..where(
              (w) =>
                  w.ownerId.equals(_owner) &
                  w.status.equals('completed') &
                  w.deletedAt.isNull() &
                  w.date.isBiggerOrEqualValue(cutoff),
            ))
            .get();
    final workoutCounts = <DateTime, int>{};
    for (final row in workoutRows) {
      final week = _startOfWeek(row.date);
      workoutCounts[week] = (workoutCounts[week] ?? 0) + 1;
    }

    final query =
        _db.select(_db.workoutSets).join([
          innerJoin(
            _db.exercises,
            _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
          ),
          innerJoin(
            _db.workouts,
            _db.workouts.id.equalsExp(_db.exercises.workoutId),
          ),
        ])..where(
          _db.workouts.ownerId.equals(_owner) &
              _db.workouts.status.equals('completed') &
              _db.workouts.deletedAt.isNull() &
              _db.workouts.date.isBiggerOrEqualValue(cutoff),
        );
    final rows = await query.get();
    final volumes = <DateTime, double>{};
    for (final row in rows) {
      final set = row.readTable(_db.workoutSets);
      final workout = row.readTable(_db.workouts);
      final week = _startOfWeek(workout.date);
      volumes[week] = (volumes[week] ?? 0) + set.weight * set.reps;
    }

    return List.generate(count, (index) {
      final week = cutoff.add(Duration(days: 7 * index));
      return WeeklyActivity(
        weekStart: week,
        workouts: workoutCounts[week] ?? 0,
        volume: volumes[week] ?? 0,
      );
    });
  }

  @override
  Future<StatisticsOverview> statisticsOverview() async {
    final bodyweightRow = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals('bodyweight:$_owner'))).getSingleOrNull();
    final fallbackBodyweight = double.tryParse(bodyweightRow?.value ?? '');

    final query =
        _db.select(_db.workoutSets).join([
            innerJoin(
              _db.exercises,
              _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
            ),
            innerJoin(
              _db.workouts,
              _db.workouts.id.equalsExp(_db.exercises.workoutId),
            ),
            leftOuterJoin(
              _db.exerciseTemplates,
              _db.exerciseTemplates.id.equalsExp(_db.exercises.templateId),
            ),
          ])
          ..where(
            _db.workouts.ownerId.equals(_owner) &
                _db.workouts.status.equals('completed') &
                _db.workouts.deletedAt.isNull(),
          )
          ..orderBy([
            OrderingTerm.asc(_db.workouts.date),
            OrderingTerm.asc(_db.workouts.id),
            OrderingTerm.asc(_db.exercises.position),
            OrderingTerm.asc(_db.workoutSets.position),
          ]);

    final rows = await query.get();
    final accumulators = <String, _SessionAccumulator>{};

    for (final row in rows) {
      final workout = row.readTable(_db.workouts);
      final exercise = row.readTable(_db.exercises);
      final set = row.readTable(_db.workoutSets);
      final template = row.readTableOrNull(_db.exerciseTemplates);
      final exerciseKey =
          exercise.templateId ?? 'name:${exercise.name.trim().toLowerCase()}';
      final exerciseType = ExerciseType.fromValue(template?.exerciseType);
      final bodyweight = workout.bodyweight ?? fallbackBodyweight;
      final effectiveWeight = _effectiveWeight(
        exerciseType: exerciseType,
        weight: set.weight,
        bodyweight: bodyweight,
      );
      final rir = set.rir < 0 ? 0 : set.rir;
      final estimatedOneRm =
          effectiveWeight * (1 + (set.reps + (rir > 5 ? 5 : rir)) / 30.0);
      final volume =
          effectiveWeight *
          set.reps *
          (1 - rir * 0.05).clamp(0.5, 1.0).toDouble();

      final key = '$exerciseKey|${workout.id}';
      final accumulator = accumulators.putIfAbsent(
        key,
        () => _SessionAccumulator(
          templateId: exerciseKey,
          exerciseName: template?.name ?? exercise.name,
          muscleGroup: template?.category ?? 'Other',
          exerciseType: exerciseType,
          workoutId: workout.id,
          workoutName: workout.name,
          date: workout.date,
        ),
      );
      accumulator.sets.add(
        SetPerformance(
          weight: effectiveWeight,
          reps: set.reps,
          rir: rir,
          estimatedOneRm: estimatedOneRm,
          volume: volume,
        ),
      );
    }

    final sessionsByExercise = <String, List<ExerciseSession>>{};
    final metadata = <String, _SessionAccumulator>{};
    for (final accumulator in accumulators.values) {
      sessionsByExercise
          .putIfAbsent(accumulator.templateId, () => [])
          .add(accumulator.toSession());
      metadata[accumulator.templateId] = accumulator;
    }

    final exercises = <ExerciseProgress>[];
    for (final entry in sessionsByExercise.entries) {
      final sessions = entry.value
        ..sort((a, b) {
          final byDate = a.date.compareTo(b.date);
          return byDate != 0 ? byDate : a.workoutId.compareTo(b.workoutId);
        });
      final meta = metadata[entry.key]!;
      final latest = sessions.last;
      final previous = sessions.length < 2
          ? null
          : sessions[sessions.length - 2];
      final strengthChange = previous == null || previous.strength <= 0
          ? null
          : ((latest.strength - previous.strength) / previous.strength) * 100;
      final avgRirChange = previous == null
          ? null
          : latest.avgRir - previous.avgRir;
      final status = _progressionStatus(
        previous: previous,
        latest: latest,
        strengthChange: strengthChange,
        avgRirChange: avgRirChange,
      );

      exercises.add(
        ExerciseProgress(
          templateId: entry.key,
          name: meta.exerciseName,
          muscleGroup: meta.muscleGroup,
          exerciseType: meta.exerciseType,
          status: status,
          strengthChangePercent: strengthChange,
          sessions: sessions,
        ),
      );
    }

    exercises.sort((a, b) => a.name.compareTo(b.name));

    final weekStart = _startOfWeek(DateTime.now());
    final weekSessions = [
      for (final exercise in exercises)
        for (final session in exercise.sessions)
          if (!session.date.isBefore(weekStart)) session,
    ];
    final workoutIds = {for (final session in weekSessions) session.workoutId};
    final workingSetsThisWeek = weekSessions.fold<int>(
      0,
      (total, session) => total + session.setCount,
    );
    final volumeThisWeek = weekSessions.fold<double>(
      0,
      (total, session) => total + session.volume,
    );

    final groups = <String, List<ExerciseProgress>>{};
    for (final exercise in exercises) {
      groups.putIfAbsent(exercise.muscleGroup, () => []).add(exercise);
    }
    final muscleGroups = <MuscleGroupProgress>[
      for (final entry in groups.entries)
        MuscleGroupProgress(
          muscleGroup: entry.key,
          exercises: entry.value,
          workingSetsThisWeek: entry.value.fold<int>(
            0,
            (total, exercise) =>
                total +
                exercise.sessions
                    .where((session) => !session.date.isBefore(weekStart))
                    .fold<int>(0, (sum, session) => sum + session.setCount),
          ),
          volumeThisWeek: entry.value.fold<double>(
            0,
            (total, exercise) =>
                total +
                exercise.sessions
                    .where((session) => !session.date.isBefore(weekStart))
                    .fold<double>(0, (sum, session) => sum + session.volume),
          ),
        ),
    ]..sort((a, b) => a.muscleGroup.compareTo(b.muscleGroup));

    return StatisticsOverview(
      workoutsThisWeek: workoutIds.length,
      workingSetsThisWeek: workingSetsThisWeek,
      volumeThisWeek: volumeThisWeek,
      exercises: exercises,
      muscleGroups: muscleGroups,
    );
  }

  double _effectiveWeight({
    required ExerciseType exerciseType,
    required double weight,
    required double? bodyweight,
  }) {
    if (exerciseType == ExerciseType.weighted) return weight;
    final base = bodyweight ?? 0;
    if (exerciseType == ExerciseType.assisted) {
      return (base - weight).clamp(0, double.infinity).toDouble();
    }
    return base + weight;
  }

  ProgressionStatus _progressionStatus({
    required ExerciseSession? previous,
    required ExerciseSession latest,
    required double? strengthChange,
    required double? avgRirChange,
  }) {
    if (previous == null) return ProgressionStatus.newLift;

    final progressing =
        (strengthChange != null && strengthChange > 1.5) ||
        (strengthChange != null &&
            strengthChange >= -0.5 &&
            avgRirChange != null &&
            avgRirChange >= 0.5);
    if (progressing) return ProgressionStatus.progressing;

    final falling =
        (strengthChange != null && strengthChange < -1.5) ||
        (latest.avgReps < previous.avgReps &&
            avgRirChange != null &&
            avgRirChange <= -1.0);
    if (falling) return ProgressionStatus.falling;

    return ProgressionStatus.holding;
  }

  @override
  Future<List<PersonalRecord>> personalRecords() async {
    final exercises = await savedExercises();
    final records = <PersonalRecord>[];

    for (final exercise in exercises) {
      final history = await exerciseHistory(exercise.id);
      final logged = history
          .where((set) => set.weight > 0 && set.reps > 0)
          .toList();
      if (logged.isEmpty) continue;

      final bestWeight = logged.reduce((a, b) {
        final byWeight = b.weight.compareTo(a.weight);
        if (byWeight != 0) return byWeight > 0 ? b : a;
        final byReps = b.reps.compareTo(a.reps);
        if (byReps != 0) return byReps > 0 ? b : a;
        return b.volume > a.volume ? b : a;
      });
      final bestEstimatedOneRm = logged.reduce(
        (a, b) => b.estimatedOneRm > a.estimatedOneRm ? b : a,
      );
      final bestVolume = logged.reduce((a, b) => b.volume > a.volume ? b : a);
      final bestReps = logged.reduce((a, b) {
        final byReps = b.reps.compareTo(a.reps);
        if (byReps != 0) return byReps > 0 ? b : a;
        return b.weight > a.weight ? b : a;
      });

      final prs = await manualPrs(exercise.id);
      final manualPr = prs.isEmpty ? null : prs.first;

      records.add(
        PersonalRecord(
          templateId: exercise.id,
          exerciseName: exercise.name,
          setCount: logged.length,
          bestWeight: bestWeight,
          bestEstimatedOneRm: bestEstimatedOneRm,
          bestVolume: bestVolume,
          bestReps: bestReps,
          manualPr: manualPr,
        ),
      );
    }

    records.sort((a, b) {
      final byE1rm = b.bestEstimatedOneRm.estimatedOneRm.compareTo(
        a.bestEstimatedOneRm.estimatedOneRm,
      );
      return byE1rm != 0 ? byE1rm : a.exerciseName.compareTo(b.exerciseName);
    });
    return records;
  }

  @override
  Future<int> exercisePrRepCount(String templateId) async {
    final row =
        await (_db.select(
              _db.exerciseTemplates,
            )..where((t) => t.id.equals(templateId) & t.ownerId.equals(_owner)))
            .getSingleOrNull();
    final stored = row?.prRepCount ?? 1;
    return stored == 5 ? 5 : 1;
  }

  @override
  Future<void> setExercisePrRepCount(String templateId, int repCount) async {
    final normalized = repCount == 5 ? 5 : 1;
    await (_db.update(
      _db.exerciseTemplates,
    )..where((t) => t.id.equals(templateId) & t.ownerId.equals(_owner))).write(
      ExerciseTemplatesCompanion(
        prRepCount: Value(normalized),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<List<ManualPr>> manualPrs(String templateId) async {
    final rows =
        await (_db.select(_db.exercisePrs)
              ..where(
                (p) =>
                    p.ownerId.equals(_owner) &
                    p.templateId.equals(templateId) &
                    p.deletedAt.isNull(),
              )
              ..orderBy([(p) => OrderingTerm.desc(p.date)]))
            .get();

    return rows
        .map(
          (row) => ManualPr(
            id: row.id,
            templateId: row.templateId,
            repCount: row.repCount,
            weight: row.weight,
            date: row.date,
          ),
        )
        .toList();
  }

  @override
  Future<ManualPr> addManualPr({
    required String templateId,
    required int repCount,
    required double weight,
  }) async {
    final now = DateTime.now();
    final pr = ManualPr(
      id: const Uuid().v4(),
      templateId: templateId,
      repCount: repCount == 5 ? 5 : 1,
      weight: weight,
      date: now,
    );
    await _db
        .into(_db.exercisePrs)
        .insert(
          ExercisePrsCompanion.insert(
            id: pr.id,
            ownerId: Value(_owner),
            templateId: pr.templateId,
            repCount: pr.repCount,
            weight: pr.weight,
            date: pr.date,
            updatedAt: Value(now),
          ),
        );
    return pr;
  }

  @override
  Future<void> deleteManualPr(String id) async {
    final now = DateTime.now();
    await (_db.update(
      _db.exercisePrs,
    )..where((p) => p.id.equals(id) & p.ownerId.equals(_owner))).write(
      ExercisePrsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  @override
  Future<List<ExerciseTemplate>> loadTemplatesForSync() async {
    final rows = await (_db.select(
      _db.exerciseTemplates,
    )..where((t) => t.ownerId.equals(_owner))).get();

    return rows
        .map(
          (row) => ExerciseTemplate(
            id: row.id,
            name: row.name,
            normalizedName: row.normalizedName,
            category: row.category,
            exerciseType: ExerciseType.fromValue(row.exerciseType),
            prRepCount: row.prRepCount,
            createdAt: row.createdAt,
            updatedAt: row.updatedAt,
            deletedAt: row.deletedAt,
          ),
        )
        .toList();
  }

  @override
  Future<void> replaceSyncedTemplate(ExerciseTemplate template) async {
    final existing =
        await (_db.select(_db.exerciseTemplates)..where(
              (t) =>
                  t.ownerId.equals(_owner) &
                  t.normalizedName.equals(template.normalizedName),
            ))
            .getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.exerciseTemplates)
          .insert(
            ExerciseTemplatesCompanion.insert(
              id: template.id,
              ownerId: Value(_owner),
              name: template.name,
              normalizedName: template.normalizedName,
              category: Value(template.category),
              exerciseType: Value(template.exerciseType.value),
              prRepCount: Value(template.prRepCount),
              createdAt: template.createdAt,
              updatedAt: template.updatedAt,
              deletedAt: Value(template.deletedAt),
            ),
          );
      return;
    }

    await (_db.update(
      _db.exerciseTemplates,
    )..where((t) => t.id.equals(existing.id) & t.ownerId.equals(_owner))).write(
      ExerciseTemplatesCompanion(
        name: Value(template.name),
        category: Value(template.category),
        exerciseType: Value(template.exerciseType.value),
        prRepCount: Value(template.prRepCount),
        updatedAt: Value(template.updatedAt),
        deletedAt: Value(template.deletedAt),
      ),
    );
  }

  @override
  Future<List<ManualPrSyncRecord>> loadManualPrsForSync() async {
    final query = _db.select(_db.exercisePrs).join([
      innerJoin(
        _db.exerciseTemplates,
        _db.exerciseTemplates.id.equalsExp(_db.exercisePrs.templateId),
      ),
    ])..where(_db.exercisePrs.ownerId.equals(_owner));

    final rows = await query.get();
    return rows.map((row) {
      final pr = row.readTable(_db.exercisePrs);
      final template = row.readTable(_db.exerciseTemplates);
      return ManualPrSyncRecord(
        id: pr.id,
        exerciseName: template.name,
        normalizedName: template.normalizedName,
        repCount: pr.repCount,
        weight: pr.weight,
        date: pr.date,
        updatedAt: pr.updatedAt ?? pr.date,
        deletedAt: pr.deletedAt,
      );
    }).toList();
  }

  @override
  Future<void> replaceSyncedManualPr(ManualPrSyncRecord pr) async {
    final templateId = await resolveExerciseTemplate(
      _db,
      ownerId: _owner,
      name: pr.exerciseName,
      restoreDeleted: false,
    );

    final existing =
        await (_db.select(_db.exercisePrs)
              ..where((p) => p.id.equals(pr.id) & p.ownerId.equals(_owner)))
            .getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.exercisePrs)
          .insert(
            ExercisePrsCompanion.insert(
              id: pr.id,
              ownerId: Value(_owner),
              templateId: templateId,
              repCount: pr.repCount,
              weight: pr.weight,
              date: pr.date,
              updatedAt: Value(pr.updatedAt),
              deletedAt: Value(pr.deletedAt),
            ),
          );
      return;
    }

    await (_db.update(
      _db.exercisePrs,
    )..where((p) => p.id.equals(pr.id) & p.ownerId.equals(_owner))).write(
      ExercisePrsCompanion(
        templateId: Value(templateId),
        repCount: Value(pr.repCount),
        weight: Value(pr.weight),
        date: Value(pr.date),
        updatedAt: Value(pr.updatedAt),
        deletedAt: Value(pr.deletedAt),
      ),
    );
  }

  @override
  Future<int> workoutsThisWeek() async {
    final start = _startOfWeek(DateTime.now());
    final rows =
        await (_db.select(_db.workouts)..where(
              (w) =>
                  w.ownerId.equals(_owner) &
                  w.status.equals('completed') &
                  w.deletedAt.isNull() &
                  w.date.isBiggerOrEqualValue(start),
            ))
            .get();
    return rows.length;
  }

  @override
  Future<double> volumeThisWeek() async {
    final start = _startOfWeek(DateTime.now());
    final query =
        _db.select(_db.workoutSets).join([
          innerJoin(
            _db.exercises,
            _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
          ),
          innerJoin(
            _db.workouts,
            _db.workouts.id.equalsExp(_db.exercises.workoutId),
          ),
        ])..where(
          _db.workouts.ownerId.equals(_owner) &
              _db.workouts.status.equals('completed') &
              _db.workouts.deletedAt.isNull() &
              _db.workouts.date.isBiggerOrEqualValue(start),
        );

    final rows = await query.get();
    return rows.fold<double>(0, (total, row) {
      final set = row.readTable(_db.workoutSets);
      return total + set.weight * set.reps;
    });
  }

  DateTime _startOfWeek(DateTime date) {
    final monday = date.subtract(Duration(days: date.weekday - 1));
    return DateTime(monday.year, monday.month, monday.day);
  }
}

class _SessionAccumulator {
  _SessionAccumulator({
    required this.templateId,
    required this.exerciseName,
    required this.muscleGroup,
    required this.exerciseType,
    required this.workoutId,
    required this.workoutName,
    required this.date,
  });

  final String templateId;
  final String exerciseName;
  final String muscleGroup;
  final ExerciseType exerciseType;
  final String workoutId;
  final String workoutName;
  final DateTime date;
  final List<SetPerformance> sets = [];

  ExerciseSession toSession() {
    final strength = sets.fold<double>(
      0,
      (best, set) => set.estimatedOneRm > best ? set.estimatedOneRm : best,
    );
    final volume = sets.fold<double>(0, (total, set) => total + set.volume);
    final avgRir = sets.isEmpty
        ? 0.0
        : sets.fold<int>(0, (total, set) => total + set.rir) / sets.length;
    final avgReps = sets.isEmpty
        ? 0.0
        : sets.fold<int>(0, (total, set) => total + set.reps) / sets.length;
    return ExerciseSession(
      workoutId: workoutId,
      workoutName: workoutName,
      date: date,
      strength: strength,
      volume: volume,
      avgRir: avgRir,
      avgReps: avgReps,
      sets: List.unmodifiable(sets),
    );
  }
}
