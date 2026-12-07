import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/repositories/settings_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('weekly goals can be edited in settings', (tester) async {
    await pumpApp(tester);

    await openSection(tester, 'settings');
    await tester.enterText(find.byKey(const Key('workouts-goal-field')), '5');

    final saveButton = find.byKey(const Key('save-goals-button'));
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Weekly goals saved'), findsOneWidget);

    await openSection(tester, 'home');

    expect(find.text('0 / 5'), findsOneWidget);
    expect(find.text('Volume'), findsNothing);

    await openSection(tester, 'statistics');

    expect(find.text('Weekly goals'), findsOneWidget);
    expect(find.text('0 / 5'), findsOneWidget);
  });

  testWidgets('theme mode toggle switches appearance and persists selection', (
    tester,
  ) async {
    final database = await pumpApp(tester);
    final settings = DriftSettingsRepository(database);

    expect(appBrightness(tester), Brightness.light);

    await openSection(tester, 'settings');
    expect(find.byKey(const Key('theme-mode-selector')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('theme-mode-dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-dark')));
    await tester.pumpAndSettle();

    expect(appBrightness(tester), Brightness.dark);
    expect(await settings.loadThemeMode(), ThemeMode.dark);
    expect(
      tester
          .widget<RadioGroup<ThemeMode>>(
            find.byKey(const Key('theme-mode-selector')),
          )
          .groupValue,
      ThemeMode.dark,
    );

    await tester.ensureVisible(find.byKey(const Key('theme-mode-light')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-light')));
    await tester.pumpAndSettle();

    expect(appBrightness(tester), Brightness.light);
    expect(await settings.loadThemeMode(), ThemeMode.light);

    await tester.ensureVisible(find.byKey(const Key('theme-mode-system')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-mode-system')));
    await tester.pumpAndSettle();

    expect(await settings.loadThemeMode(), ThemeMode.system);
    expect(appBrightness(tester), Brightness.light);
  });

  testWidgets('persisted theme mode is applied on startup', (tester) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    await DriftSettingsRepository(database).saveThemeMode(ThemeMode.dark);
    await pumpApp(tester, existingDatabase: database);

    expect(appBrightness(tester), Brightness.dark);

    await openSection(tester, 'settings');
    expect(
      tester
          .widget<RadioGroup<ThemeMode>>(
            find.byKey(const Key('theme-mode-selector')),
          )
          .groupValue,
      ThemeMode.dark,
    );
  });
}
