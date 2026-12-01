import 'package:flutter/material.dart';
import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/models/weekly_goals.dart';

abstract class SettingsRepository {
  Future<WeeklyGoals> loadGoals();
  Future<void> saveGoals(WeeklyGoals goals);
  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
  Future<DateTime?> loadLastSyncAt();
  Future<void> saveLastSyncAt(DateTime value);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  static const _workoutsKey = 'weekly_workouts_goal';
  static const _themeModeKey = 'theme_mode';
  static const _lastSyncKey = 'last_sync_at';

  @override
  Future<WeeklyGoals> loadGoals() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_workoutsKey)))
        .getSingleOrNull();
    final parsedWorkouts = int.tryParse(row?.value ?? '');

    return WeeklyGoals(
      workouts: parsedWorkouts != null && parsedWorkouts > 0
          ? parsedWorkouts
          : WeeklyGoals.defaultGoals.workouts,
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

  @override
  Future<DateTime?> loadLastSyncAt() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_lastSyncKey)))
        .getSingleOrNull();
    return DateTime.tryParse(row?.value ?? '');
  }

  @override
  Future<void> saveLastSyncAt(DateTime value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _lastSyncKey,
            value: value.toUtc().toIso8601String(),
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
