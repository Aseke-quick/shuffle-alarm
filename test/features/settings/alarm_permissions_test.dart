import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';
import 'package:shuffle_alarm/platform/providers.dart';

import '../../data/memory_database.dart';
import '../../platform/fake_platform.dart';
import 'reminder_app.dart';

void main() {
  setUp(useMemorySettings);

  Future<void> open(
    WidgetTester tester,
    FakeAlarmPermissions permissions, {
    bool noAlarms = false,
  }) async {
    final db = memoryDatabase();
    addTearDown(db.close);
    await openWithReminder(
      tester,
      db: db,
      notifications: allowedNotifications(),
      now: DateTime(2026, 12, 24, 12),
      alarms: noAlarms ? [] : null,
      overrides: [alarmPermissionsProvider.overrideWithValue(permissions)],
    );
  }

  const card = 'Your alarm may not ring';

  testWidgets('a card opens the screen, which asks only on a tap, and reads '
      'again when the app comes back', (tester) async {
    final permissions = FakeAlarmPermissions({AlarmPermission.fullScreen});
    await open(tester, permissions);
    expect(find.text(card), findsOneWidget);

    await tester.tap(find.text('See what is missing'));
    await tester.pumpAndSettle();
    expect(permissions.requested, isEmpty);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(permissions.requested, [AlarmPermission.fullScreen]);

    permissions.missingNow = {};
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Allow'), findsNothing);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text(card), findsNothing);
  });

  testWidgets('no card without something missing', (tester) async {
    await open(tester, FakeAlarmPermissions());
    expect(find.text(card), findsNothing);
  });

  testWidgets('the first saved alarm opens the screen, and Not now leaves', (
    tester,
  ) async {
    await open(
      tester,
      FakeAlarmPermissions({AlarmPermission.notifications}),
      noAlarms: true,
    );
    expect(find.text(card), findsNothing);
    await tester.tap(find.text('New alarm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save alarm'));
    await tester.pumpAndSettle();
    expect(find.text('Make alarms ring'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text(card), findsOneWidget);
  });

  testWidgets('an iPhone has one permission, for its alarms', (tester) async {
    final permissions = FakeAlarmPermissions(
      {AlarmPermission.alarms},
      const [AlarmPermission.alarms],
    );
    await open(tester, permissions);
    await tester.tap(find.text('See what is missing'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsNothing);
    expect(find.text('Battery saving'), findsNothing);

    // The answer counts at once, without a change of the app.
    permissions.missingNow = {};
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(permissions.requested, [AlarmPermission.alarms]);
    expect(find.text('Allowed'), findsOneWidget);
  });

  testWidgets('an iPhone before iOS 26 is told to update', (tester) async {
    await open(
      tester,
      FakeAlarmPermissions(
        {AlarmPermission.newerSystem},
        const [AlarmPermission.alarms],
      ),
    );
    expect(find.text('Alarms need iOS 26'), findsOneWidget);
    expect(find.text('See what is missing'), findsNothing);
  });
}
