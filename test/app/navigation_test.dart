import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/test_app.dart';

void main() {
  testWidgets('bottom navigation switches sections', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(const Key('bottom-navigation-bar')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-statistics')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Statistics'), findsOneWidget);
    expect(
      find.text('Complete a workout to start tracking progression.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('section-friends')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Friends'), findsOneWidget);
    expect(find.byKey(const Key('friends-tab-feed')), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-settings')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    expect(find.text('Local SQLite database'), findsOneWidget);

    await tester.tap(find.byKey(const Key('section-home')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Workout'), findsOneWidget);
    expect(find.text("Today's plan"), findsOneWidget);
  });
}
