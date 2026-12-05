import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/main.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('log a workout, finish it and open it in history', (
    tester,
  ) async {
    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      MainApp(
        repository: DriftWorkoutRepository(database),
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-exercise-button')));
    await tester.pumpAndSettle();
    final bench = find.byKey(const Key('library-exercise-Barbell Bench Press'));
    await tester.ensureVisible(bench);
    await tester.pumpAndSettle();
    await tester.tap(bench);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('weight-0-0')), '100');
    await tester.enterText(find.byKey(const Key('reps-0-0')), '5');
    await tester.enterText(find.byKey(const Key('rir-0-0')), '2');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('finish-workout-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finish-workout-confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('history-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Barbell Bench Press'), findsNothing);
    expect(find.byType(ListTile), findsWidgets);
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.textContaining('100 kg'), findsOneWidget);
  });
}
