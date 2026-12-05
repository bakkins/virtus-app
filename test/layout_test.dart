import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/data/database.dart' as db;
import 'package:virtus_app/main.dart';
import 'package:virtus_app/models/exercise.dart';
import 'package:virtus_app/models/workout.dart';
import 'package:virtus_app/models/workout_set.dart';
import 'package:virtus_app/repositories/drift_workout_repository.dart';
import 'package:virtus_app/repositories/routine_repository.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import 'package:virtus_app/repositories/statistics_repository.dart';

void main() {
  testWidgets('home and settings fit a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final database = db.AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final store = DriftWorkoutRepository(database);
    await store.saveCurrent(
      Workout(
        name: 'Long push day',
        date: DateTime.now(),
        exercises: [
          for (var i = 0; i < 8; i++)
            Exercise(
              name: 'Exercise $i',
              sets: [WorkoutSet(weight: 20 + i.toDouble(), reps: 8, rir: 2)],
            ),
        ],
      ),
    );

    await tester.pumpWidget(
      MainApp(
        repository: store,
        statisticsRepository: DriftStatisticsRepository(database),
        settingsRepository: DriftSettingsRepository(database),
        routineRepository: DriftRoutineRepository(database),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('discard-workout-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
