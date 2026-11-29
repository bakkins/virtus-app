import 'package:flutter/material.dart';
import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/models/weekly_goals.dart';

abstract class SettingsRepository {
  Future<WeeklyGoals> loadGoals();
  Future<void> saveGoals(WeeklyGoals goals);
  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  static const _workoutsKey = 'weekly_workouts_goal';
  static const _volumeKey = 'weekly_volume_goal';
  static const _themeModeKey = 'theme_mode';

  @override
  Future<WeeklyGoals> loadGoals() async {
    final rows = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.isIn([_workoutsKey, _volumeKey]))).get();
    final values = {for (final row in rows) row.key: row.value};

    final parsedWorkouts = int.tryParse(values[_workoutsKey] ?? '');
    final parsedVolume = double.tryParse(values[_volumeKey] ?? '');

    return WeeklyGoals(
      workouts: parsedWorkouts != null && parsedWorkouts > 0
          ? parsedWorkouts
          : WeeklyGoals.defaultGoals.workouts,
      volume: parsedVolume != null && parsedVolume > 0 ? parsedVolume : null,
    );
  }

  @override
  Future<void> saveGoals(WeeklyGoals goals) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _workoutsKey,
            value: goals.workouts.toString(),
          ),
        );

    if (goals.volume == null) {
      await (_db.delete(
        _db.appSettings,
      )..where((t) => t.key.equals(_volumeKey))).go();
      return;
    }

    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _volumeKey,
            value: goals.volume.toString(),
          ),
        );
  }

  @override
  Future<ThemeMode> loadThemeMode() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_themeModeKey)))
        .getSingleOrNull();
    return _parseThemeMode(row?.value);
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _themeModeKey,
            value: _themeModeValue(mode),
          ),
        );
  }

  ThemeMode _parseThemeMode(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => ThemeMode.system,
  };

  String _themeModeValue(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };
}
