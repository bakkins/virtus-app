import 'package:virtus_app/models/exercise_template.dart'
    show ExerciseTemplate, ManualPrSyncRecord;
import 'package:virtus_app/models/exercise_type.dart';
import 'package:virtus_app/models/progression.dart';
import 'package:virtus_app/models/statistics.dart';

export 'package:virtus_app/models/statistics.dart';
export 'package:virtus_app/repositories/drift_statistics_repository.dart';

abstract class StatisticsRepository {
  Future<List<SavedExercise>> savedExercises();
  Future<void> ensureTemplate({
    required String name,
    required String muscleGroup,
    ExerciseType? exerciseType,
    bool restoreDeleted = true,
  });
  Future<void> deleteTemplate(String id);
  Future<List<SetProgress>> exerciseHistory(String templateId);
  Future<LastSession?> lastSessionForExercise(String templateId);
  Future<StatisticsOverview> statisticsOverview();
  Future<List<PersonalRecord>> personalRecords();

  /// Normalized exercise names whose personal records are tracked.
  Future<Set<String>> trackedPrExercises();
  Future<void> saveTrackedPrExercises(Set<String> exercises);
  Future<List<ManualPr>> manualPrs(String templateId);
  Future<ManualPr> addManualPr({
    required String templateId,
    required int repCount,
    required double weight,
  });
  Future<void> deleteManualPr(String id);
  Future<int> workoutsThisWeek();

  /// Loads every template for the current account, including tombstones.
  Future<List<ExerciseTemplate>> loadTemplatesForSync();

  /// Applies a remote template row, merging by normalized exercise name.
  Future<void> replaceSyncedTemplate(ExerciseTemplate template);

  /// Loads every manual PR for the current account, including tombstones.
  Future<List<ManualPrSyncRecord>> loadManualPrsForSync();

  /// Applies a remote manual PR row.
  Future<void> replaceSyncedManualPr(ManualPrSyncRecord pr);
}
