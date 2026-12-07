import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/models/weekly_goals.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import '../support/test_repos.dart';

void main() {
  late TestRepos repos;
  late DriftSettingsRepository settings;
  late db.AppDatabase database;
  setUp(() {
    repos = TestRepos();
    settings = repos.settings;
    database = repos.database;
  });
  tearDown(() => repos.close());

  test('weekly goals default to three workouts', () async {
    final goals = await settings.loadGoals();

    expect(goals.workouts, 3);
  });

  test('weekly goals persist selected workout target', () async {
    await settings.saveGoals(const WeeklyGoals(workouts: 5));

    final saved = await settings.loadGoals();
    expect(saved.workouts, 5);

    await settings.saveGoals(const WeeklyGoals(workouts: 2));

    final updated = await settings.loadGoals();
    expect(updated.workouts, 2);
  });

  test('invalid stored goals fall back to defaults', () async {
    await database
        .into(database.appSettings)
        .insert(
          db.AppSettingsCompanion.insert(
            key: 'weekly_workouts_goal:local',
            value: 'not a number',
          ),
        );

    final goals = await settings.loadGoals();

    expect(goals.workouts, 3);
  });

  test('theme mode defaults to system and persists selection', () async {
    expect(await settings.loadThemeMode(), ThemeMode.system);

    await settings.saveThemeMode(ThemeMode.dark);
    expect(await settings.loadThemeMode(), ThemeMode.dark);

    await settings.saveThemeMode(ThemeMode.light);
    expect(await settings.loadThemeMode(), ThemeMode.light);

    await settings.saveThemeMode(ThemeMode.system);
    expect(await settings.loadThemeMode(), ThemeMode.system);
  });

  test('invalid stored theme mode falls back to system', () async {
    await database
        .into(database.appSettings)
        .insert(
          db.AppSettingsCompanion.insert(key: 'theme_mode', value: 'neon'),
        );

    expect(await settings.loadThemeMode(), ThemeMode.system);
  });

  test('last sync timestamp persists', () async {
    expect(await settings.loadLastSyncAt(), isNull);

    final syncedAt = DateTime(2026, 12, 1, 10, 30);
    await settings.saveLastSyncAt(syncedAt);

    expect(await settings.loadLastSyncAt(), syncedAt.toUtc());
  });
}
