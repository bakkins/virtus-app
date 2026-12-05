import 'package:flutter/material.dart';
import 'package:virtus_app/data/database.dart';
import 'package:virtus_app/data/local_account.dart';
import 'package:virtus_app/data/local_owner.dart';
import 'package:virtus_app/models/weekly_goals.dart';

abstract class SettingsRepository {
  Future<WeeklyGoals> loadGoals();
  Future<void> saveGoals(WeeklyGoals goals);
  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
  Future<DateTime?> loadLastSyncAt();
  Future<void> saveLastSyncAt(DateTime value);
  Future<double?> loadBodyweight();
  Future<void> saveBodyweight(double value);
  Future<bool> isOnboardingComplete();
  Future<void> completeOnboarding();
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db, {this.account});

  final AppDatabase _db;
  final LocalAccountScope? account;

  static const _themeModeKey = 'theme_mode';
  static const _onboardingKey = 'onboarding_completed';

  String get _owner => account?.ownerId ?? localOwnerId;

  String _scopedKey(String key) => '$key:$_owner';

  @override
  Future<WeeklyGoals> loadGoals() async {
    final row =
        await (_db.select(_db.appSettings)
              ..where((t) => t.key.equals(_scopedKey('weekly_workouts_goal'))))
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
            key: _scopedKey('weekly_workouts_goal'),
            value: goals.workouts.toString(),
          ),
        );
  }

  @override
  Future<ThemeMode> loadThemeMode() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_themeModeKey))).getSingleOrNull();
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
    final row =
        await (_db.select(_db.appSettings)
              ..where((t) => t.key.equals(_scopedKey('last_sync_at'))))
            .getSingleOrNull();
    return DateTime.tryParse(row?.value ?? '');
  }

  @override
  Future<void> saveLastSyncAt(DateTime value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _scopedKey('last_sync_at'),
            value: value.toUtc().toIso8601String(),
          ),
        );
  }

  @override
  Future<double?> loadBodyweight() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_scopedKey('bodyweight')))).getSingleOrNull();
    final value = double.tryParse(row?.value ?? '');
    return value != null && value > 0 ? value : null;
  }

  @override
  Future<void> saveBodyweight(double value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _scopedKey('bodyweight'),
            value: value.toString(),
          ),
        );
  }

  @override
  Future<bool> isOnboardingComplete() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(_onboardingKey))).getSingleOrNull();
    return row?.value == 'true';
  }

  @override
  Future<void> completeOnboarding() async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: _onboardingKey, value: 'true'),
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
