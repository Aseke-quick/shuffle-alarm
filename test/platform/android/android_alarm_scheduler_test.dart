import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/due_rings.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/models/clock_time.dart';
import 'package:shuffle_alarm/platform/android/android_alarm_scheduler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final seven = DateTime(2026, 11, 11, 7);
  final once = _alarm('once');
  final daily = _alarm('daily', days: {1, 2, 3, 4, 5, 6, 7});

  late _Phone phone;
  late AndroidAlarmScheduler scheduler;
  late List<DueRing> due;
  setUp(() {
    phone = _Phone();
    scheduler = AndroidAlarmScheduler(now: () => seven);
    due = [];
    scheduler.dueRings.listen(due.add);
  });
  tearDown(() => scheduler.dispose());

  test('gives Android the alarms that are on', () async {
    scheduler.watch([once, daily, _alarm('off', enabled: false)]);
    await pumpEventQueue();

    expect(phone.alarms, [
      {'id': 'once', 'hour': 7, 'minute': 0, 'days': <int>[]},
      {
        'id': 'daily',
        'hour': 7,
        'minute': 0,
        'days': [1, 2, 3, 4, 5, 6, 7],
      },
    ]);
  });

  test('a ring that fires while the app runs comes due once', () async {
    scheduler.watch([daily]);
    await pumpEventQueue();

    phone.fire('daily', seven);
    await phone.tellFired();
    await phone.tellFired();

    expect(due, [DueRing(daily, scheduledFor: seven)]);
    expect(phone.alarms, hasLength(1));
  });

  test('a ring that fired while the app was closed comes due', () async {
    phone.fire('daily', seven);
    await phone.tellFired();
    expect(phone.calls, isEmpty, reason: 'It does not know the alarms yet');

    scheduler.watch([daily]);
    await pumpEventQueue();

    expect(due, [DueRing(daily, scheduledFor: seven)]);
  });

  test('a one-time alarm that rang is not set again until the person '
      'switches it on again', () async {
    phone.fire('once', seven);
    scheduler.watch([once]);
    await pumpEventQueue();
    expect(due, [DueRing(once, scheduledFor: seven)]);
    expect(phone.alarms, isEmpty);

    // Another alarm changes before the app has switched this one off.
    scheduler.watch([once, daily]);
    await pumpEventQueue();
    expect(phone.ids, ['daily']);

    scheduler.watch([once.copyWith(enabled: false), daily]);
    await pumpEventQueue();
    scheduler.watch([once, daily]);
    await pumpEventQueue();
    expect(phone.ids, ['once', 'daily']);
  });

  test('a ring of an alarm that is gone or off does not come due', () async {
    phone
      ..fire('gone', seven)
      ..fire('off', seven);
    scheduler.watch([_alarm('off', enabled: false)]);
    await pumpEventQueue();

    expect(due, isEmpty);
  });

  group('a snooze', () {
    final ring = DueRing(
      daily,
      scheduledFor: seven,
      startsAt: seven.add(const Duration(minutes: 5, microseconds: 1)),
      snoozedSoundId: 'sound',
    );

    test('comes back when Android fires it, with its sound', () async {
      scheduler
        ..watch([daily])
        ..schedule(ring);
      await pumpEventQueue();
      final at = seven.millisecondsSinceEpoch + 5 * 60 * 1000 + 1;
      expect(phone.calls.last.arguments, {
        'id': 'daily',
        'scheduledFor': seven.millisecondsSinceEpoch,
        'at': at,
      });

      phone.fire('daily', seven, snoozedUntil: at);
      await phone.tellFired();
      await phone.tellFired();
      expect(due, [ring]);
    });

    test('that ended while the app was closed comes due once, after the '
        'caller has noted it', () async {
      phone.fire('daily', seven, snoozedUntil: 1);
      scheduler.watch([daily]);
      await pumpEventQueue();
      expect(due, isEmpty);

      final past = DueRing(daily, scheduledFor: seven, snoozedSoundId: 'sound');
      scheduler.schedule(past);
      expect(due, isEmpty);
      await pumpEventQueue();
      expect(due, [past]);
    });

    test('that is cancelled does not come back', () async {
      scheduler
        ..watch([daily])
        ..schedule(ring)
        ..cancel(ring);
      await pumpEventQueue();
      expect(phone.calls.last.method, 'cancelSnooze');

      phone.fire('daily', seven, snoozedUntil: 1);
      await phone.tellFired();
      expect(due, isEmpty);
    });
  });

  test('goes on after a call that failed', () async {
    phone.fails = true;
    scheduler.watch([once]);
    await pumpEventQueue();
    phone.fails = false;
    scheduler.watch([once, daily]);
    await pumpEventQueue();

    expect(phone.ids, ['once', 'daily']);
  });
}

Alarm _alarm(String id, {Set<int> days = const {}, bool enabled = true}) =>
    Alarm(
      id: id,
      time: ClockTime(hour: 7, minute: 0),
      repeatDays: days,
      enabled: enabled,
    );

/// The Android side of the channel.
class _Phone {
  _Phone() {
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (fails) throw PlatformException(code: 'error');
      switch (call.method) {
        case 'takeFired':
          final taken = [..._fired];
          _fired.clear();
          return taken;
        case 'setAlarms':
          alarms = call.arguments as List<Object?>;
      }
      return null;
    });
  }

  static const MethodChannel _channel = MethodChannel('wakemix/alarms');
  final TestDefaultBinaryMessenger _messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final _fired = <Map<String, Object?>>[];
  final calls = <MethodCall>[];
  List<Object?> alarms = const [];
  bool fails = false;

  List<Object?> get ids => [
    for (final alarm in alarms) (alarm! as Map<Object?, Object?>)['id'],
  ];

  void fire(String id, DateTime scheduledFor, {int? snoozedUntil}) =>
      _fired.add({
        'id': id,
        'scheduledFor': scheduledFor.millisecondsSinceEpoch,
        'snoozedUntil': snoozedUntil,
      });

  Future<void> tellFired() async {
    unawaited(
      _messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(const MethodCall('fired')),
        (_) {},
      ),
    );
    await pumpEventQueue();
  }
}
