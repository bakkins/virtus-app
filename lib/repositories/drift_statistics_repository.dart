import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:virtus_app/data/database.dart' hide ExerciseTemplate;
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/data/pr_tracking.dart';
import 'package:virtus_app/domain/progression_engine.dart';
import 'package:virtus_app/domain/progression_rules.dart';
import 'package:virtus_app/models/exercise_template.dart'
    show ExerciseTemplate, ManualPrSyncRecord;
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';
import 'package:virtus_app/repositories/template_resolver.dart';

class DriftStatisticsRepository implements StatisticsRepository {
  DriftStatisticsRepository(this._db, {this.account});

  final AppDatabase _db;
  final LocalAccountScope? account;

  String get _owner => account?.ownerId ?? localOwnerId;

  static const _trackedPrKey = 'tracked_pr_exercises';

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
    ExerciseType? exerciseType,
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
    final fallbackBodyweight = await _loadBodyweight();
    final rows = await _historyRows(templateId: templateId);
    return rows.map((row) => _progressForRow(row, fallbackBodyweight)).toList();
  }

  Future<Map<String, List<SetProgress>>> _allExerciseHistory() async {
    final fallbackBodyweight = await _loadBodyweight();
    final rows = await _historyRows();
    final history = <String, List<SetProgress>>{};

    for (final row in rows) {
      final exercise = row.readTable(_db.exercises);
      final templateId = exercise.templateId;
      if (templateId == null) continue;
      history
          .putIfAbsent(templateId, () => [])
          .add(_progressForRow(row, fallbackBodyweight));
    }
    return history;
  }

  Future<List<TypedResult>> _historyRows({String? templateId}) async {
    var condition =
        _db.workouts.ownerId.equals(_owner) &
        _db.workouts.deletedAt.isNull() &
        _db.workouts.status.equals('completed');
    if (templateId != null) {
      condition = condition & _db.exercises.templateId.equals(templateId);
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
            leftOuterJoin(
              _db.exerciseTemplates,
              _db.exerciseTemplates.id.equalsExp(_db.exercises.templateId),
            ),
          ])
          ..where(condition)
          ..orderBy([
            OrderingTerm.desc(_db.workouts.date),
            OrderingTerm.desc(_db.workouts.id),
            OrderingTerm.asc(_db.exercises.position),
            OrderingTerm.asc(_db.workoutSets.position),
          ]);
    return query.get();
  }

  SetProgress _progressForRow(TypedResult row, double? fallbackBodyweight) {
    final set = row.readTable(_db.workoutSets);
    final exercise = row.readTable(_db.exercises);
    final workout = row.readTable(_db.workouts);
    final template = row.readTableOrNull(_db.exerciseTemplates);
    final type = ExerciseType.fromValue(template?.exerciseType);
    final load = effectiveWeight(
      type: type,
      weight: set.weight,
      bodyweight: workout.bodyweight ?? fallbackBodyweight,
    );

    return SetProgress(
      date: workout.date,
      workoutName: workout.name,
      exerciseName: exercise.name,
      weight: load,
      reps: set.reps,
      rir: set.rir,
    );
  }

  Future<double?> _loadBodyweight() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals('bodyweight:$_owner'))).getSingleOrNull();
    return double.tryParse(row?.value ?? '');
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
  Future<StatisticsOverview> statisticsOverview() async {
    final fallbackBodyweight = await _loadBodyweight();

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
      if (set.reps <= 0) continue;
      final exerciseType = ExerciseType.fromValue(template?.exerciseType);
      final bodyweight = workout.bodyweight ?? fallbackBodyweight;
      final load = effectiveWeight(
        type: exerciseType,
        weight: set.weight,
        bodyweight: bodyweight,
      );
      final rir = set.rir < 0 ? 0 : set.rir;
      final creditedRir = rir > ProgressionRules.maxRirCredit
          ? ProgressionRules.maxRirCredit
          : rir;
      final estimatedOneRm =
          load *
          (1 + (set.reps + creditedRir) / ProgressionRules.strengthRirDivisor);
      final volume =
          load *
          set.reps *
          (1 - rir * ProgressionRules.volumeRirPenalty)
              .clamp(ProgressionRules.minVolumeFactor, 1.0)
              .toDouble();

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
          weight: load,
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
      final status = progressionStatus(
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

  @override
  Future<List<PersonalRecord>> personalRecords() async {
    final exercises = await savedExercises();
    final tracked = await trackedPrExercises();
    final histories = await _allExerciseHistory();
    final manualPrs = await _allManualPrs();
    final records = <PersonalRecord>[];

    for (final exercise in exercises) {
      if (!tracked.contains(normalizeExerciseName(exercise.name))) continue;
      final history = histories[exercise.id] ?? const <SetProgress>[];
      final logged = history.where((set) => set.reps > 0).toList();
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

      final manualPr = manualPrs[exercise.id];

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
      final byWeight = b.bestWeight.weight.compareTo(a.bestWeight.weight);
      if (byWeight != 0) return byWeight;
      final byReps = b.bestWeight.reps.compareTo(a.bestWeight.reps);
      return byReps != 0 ? byReps : a.exerciseName.compareTo(b.exerciseName);
    });
    return records;
  }

  @override
  Future<Set<String>> trackedPrExercises() async {
    final stored = await _loadTrackedPrExercises();
    if (stored != null) return stored;

    // Seed the tracked list from the curated defaults. If none of the defaults
    // are in this user's library, keep every saved exercise so an existing
    // personal-record list does not disappear after this feature ships.
    final saved = await savedExercises();
    final savedNames = {
      for (final exercise in saved) normalizeExerciseName(exercise.name),
    };
    final defaults = {
      for (final name in defaultTrackedPrExercises) normalizeExerciseName(name),
    };
    final matched = defaults.intersection(savedNames);
    return matched.isNotEmpty ? matched : savedNames;
  }

  @override
  Future<void> saveTrackedPrExercises(Set<String> exercises) async {
    final normalized = [
      for (final name in exercises) normalizeExerciseName(name),
    ]..sort();
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: '$_trackedPrKey:$_owner',
            value: jsonEncode(normalized),
          ),
        );
  }

  Future<Set<String>?> _loadTrackedPrExercises() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals('$_trackedPrKey:$_owner'))).getSingleOrNull();
    final raw = row?.value;
    if (raw == null) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return {
        for (final value in decoded)
          if (value is String && value.trim().isNotEmpty)
            normalizeExerciseName(value),
      };
    } on FormatException {
      return null;
    }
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

    return rows.map(_manualPrFromRow).toList();
  }

  Future<Map<String, ManualPr>> _allManualPrs() async {
    final rows =
        await (_db.select(_db.exercisePrs)
              ..where((p) => p.ownerId.equals(_owner) & p.deletedAt.isNull())
              ..orderBy([(p) => OrderingTerm.desc(p.date)]))
            .get();

    final result = <String, ManualPr>{};
    for (final row in rows) {
      result.putIfAbsent(row.templateId, () => _manualPrFromRow(row));
    }
    return result;
  }

  ManualPr _manualPrFromRow(ExercisePr row) => ManualPr(
    id: row.id,
    templateId: row.templateId,
    repCount: row.repCount,
    weight: row.weight,
    date: row.date,
  );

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
