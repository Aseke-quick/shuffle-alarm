import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/due_rings.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/models/clock_time.dart';
import 'package:shuffle_alarm/core/ring_mix.dart';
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

    expect(due, [DueRing(daily, scheduledFor: seven, soundIds: _ids)]);
    expect(phone.alarms, hasLength(1));
  });

  test('a ring that fired while the app was closed comes due', () async {
    phone.fire('daily', seven);
    await phone.tellFired();
    expect(phone.calls, isEmpty, reason: 'It does not know the alarms yet');

    scheduler.watch([daily]);
    await pumpEventQueue();

    expect(due, [DueRing(daily, scheduledFor: seven, soundIds: _ids)]);
  });

  test('a one-time alarm that rang is not set again until the person '
      'switches it on again', () async {
    phone.fire('once', seven);
    scheduler.watch([once]);
    await pumpEventQueue();
    expect(due, [DueRing(once, scheduledFor: seven, soundIds: _ids)]);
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
        ..schedule(ring, mix: _mix);
      await pumpEventQueue();
      final at = seven.millisecondsSinceEpoch + 5 * 60 * 1000 + 1;
      expect(phone.calls.last.arguments, {
        'id': 'daily',
        'scheduledFor': seven.millisecondsSinceEpoch,
        'at': at,
        'soundId': 'sound',
        'mix': [
          ['a', 'a.wav', 1000, 21000, 0.4],
        ],
      });

      phone.fire('daily', seven, startsAt: at);
      await phone.tellFired();
      await phone.tellFired();
      expect(due.single.isSameRing(ring), isTrue);
      expect(due.single.startsAt, ring.startsAt);
      expect(due.single.snoozedSoundId, 'sound');
      expect(due.single.soundIds, _ids);
    });

    test('that ended while the app was closed comes due once, after the '
        'caller has noted it', () async {
      phone.fire('daily', seven, startsAt: 1);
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

      phone.fire('daily', seven, startsAt: 1);
      await phone.tellFired();
      expect(due, isEmpty);
    });
  });

  group('a ring that rings while the app opens', () {
    test('comes due also when its one-time alarm is off already', () async {
      phone.fire('once', seven, ringing: true);
      final off = once.copyWith(enabled: false);
      scheduler.watch([off]);
      await pumpEventQueue();

      expect(due, [DueRing(off, scheduledFor: seven, soundIds: _ids)]);
    });

    test('is the same ring when the log brings its snooze back', () async {
      final at = seven.subtract(const Duration(minutes: 6));
      phone.fire(
        'daily',
        at,
        startsAt: seven.millisecondsSinceEpoch,
        ringing: true,
      );
      scheduler.watch([daily]);
      await pumpEventQueue();
      expect(due.single.startsAt, seven);
      expect(due.single.snoozedSoundId, 'sound');

      scheduler.schedule(
        DueRing(
          daily,
          scheduledFor: at,
          startsAt: seven.subtract(const Duration(microseconds: 300)),
          snoozedSoundId: 'sound',
        ),
      );
      await pumpEventQueue();
      // So the controller knows that it rings already.
      expect(due, hasLength(2));
      expect(due.last.isSameRing(due.first), isTrue);
    });

    test('ends when its alarm is gone', () async {
      phone.fire('gone', seven, ringing: true);
      scheduler.watch([daily]);
      await pumpEventQueue();

      expect(due, isEmpty);
      final end = phone.calls.singleWhere((call) => call.method == 'endRing');
      expect(end.arguments, {
        'id': 'gone',
        'scheduledFor': seven.millisecondsSinceEpoch,
      });
    });
  });

  test('says when a ring was stopped without the app', () async {
    final stop = seven.add(const Duration(minutes: 2));
    phone.fire('daily', seven, stoppedAt: stop);
    scheduler.watch([daily]);
    await pumpEventQueue();

    expect(due.single.stoppedAt, stop);
  });

  group('a ring stopped outside the app', () {
    final stop = seven.add(const Duration(minutes: 1));

    test('while the app rang it comes out again, with its Stop', () async {
      phone.fire('once', seven, ringing: true);
      scheduler.watch([once]);
      await pumpEventQueue();
      // The app switched it off when it came due.
      scheduler.watch([once.copyWith(enabled: false)]);
      phone.fire('once', seven, stoppedAt: stop);
      await phone.tellFired();

      expect([for (final ring in due) ring.stoppedAt], [null, stop]);
      expect(due.last.isSameRing(due.first), isTrue);
    });

    test('comes out with its Snooze', () async {
      phone.fire('once', seven, ringing: true);
      scheduler.watch([once]);
      await pumpEventQueue();
      phone.fire('once', seven, snoozedAt: stop);
      await phone.tellFired();

      expect([for (final ring in due) ring.snoozedAt], [null, stop]);
    });

    test('after a Snooze waits for the log to bring the snooze back', () async {
      phone.fire(
        'daily',
        seven.subtract(const Duration(minutes: 6)),
        startsAt: seven.millisecondsSinceEpoch,
        stoppedAt: stop,
      );
      scheduler.watch([daily]);
      await pumpEventQueue();
      expect(due, isEmpty);

      scheduler.schedule(
        DueRing(
          daily,
          scheduledFor: seven.subtract(const Duration(minutes: 6)),
          startsAt: seven,
          snoozedSoundId: 'sound',
        ),
      );
      await pumpEventQueue();
      expect(due.single.stoppedAt, stop);
    });

    test(
      'ends a snooze that the app found late, before it heard of the Stop',
      () async {
        scheduler
          ..watch([daily])
          ..schedule(
            DueRing(
              daily,
              scheduledFor: seven.subtract(const Duration(minutes: 6)),
              startsAt: seven,
              snoozedSoundId: 'sound',
            ),
          );
        await pumpEventQueue();
        expect(due.single.stoppedAt, isNull);

        phone.fire(
          'daily',
          seven.subtract(const Duration(minutes: 6)),
          startsAt: seven.millisecondsSinceEpoch,
          stoppedAt: stop,
        );
        await phone.tellFired();
        expect([for (final ring in due) ring.stoppedAt], [null, stop]);
      },
    );
  });

  test('gives Android the mixes, the texts and the end of a ring', () async {
    scheduler
      ..prepare(
        {
          'daily': [_mix],
        },
        (channel: 'Alarms', title: 'Rings', stop: 'Stop', snooze: 'Snooze'),
      )
      ..ended(DueRing(daily, scheduledFor: seven));
    await pumpEventQueue();

    expect(phone.calls.first.arguments, {
      'mixes': {
        'daily': [
          [
            ['a', 'a.wav', 1000, 21000, 0.4],
          ],
        ],
      },
      'channel': 'Alarms',
      'title': 'Rings',
      'stop': 'Stop',
      'snooze': 'Snooze',
    });
    expect(phone.calls.last.method, 'endRing');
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

const _ids = ['a', 'b'];

const _mix = [
  MixClip(
    soundId: 'a',
    audioPath: 'a.wav',
    from: Duration(seconds: 1),
    to: Duration(seconds: 21),
    volume: 0.4,
  ),
];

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

  /// The ring of the alarm with [id] fires. With [startsAt], after Snooze.
  void fire(
    String id,
    DateTime scheduledFor, {
    int? startsAt,
    bool ringing = false,
    DateTime? stoppedAt,
    DateTime? snoozedAt,
  }) => _fired.add({
    'id': id,
    'scheduledFor': scheduledFor.millisecondsSinceEpoch,
    'startsAt': startsAt ?? scheduledFor.millisecondsSinceEpoch,
    'snoozedSoundId': startsAt == null ? null : 'sound',
    'soundIds': _ids,
    'stoppedAt': stoppedAt?.millisecondsSinceEpoch,
    'snoozedAt': snoozedAt?.millisecondsSinceEpoch,
    'ringing': ringing,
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
