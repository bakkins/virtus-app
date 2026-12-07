import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:virtus_app/repositories/settings_repository.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('first run onboarding saves goals and bodyweight', (
    tester,
  ) async {
    final database = await pumpApp(tester, enableOnboarding: true);

    expect(find.byKey(const Key('onboarding-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-get-started')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('onboarding-goal-field')), '4');
    await tester.enterText(
      find.byKey(const Key('onboarding-bodyweight-field')),
      '82.5',
    );
    await tester.tap(find.byKey(const Key('onboarding-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding-screen')), findsNothing);
    final settings = DriftSettingsRepository(database);
    expect((await settings.loadGoals()).workouts, 4);
    expect(await settings.loadBodyweight(), 82.5);
    expect(await settings.isOnboardingComplete(), isTrue);
  });
}
