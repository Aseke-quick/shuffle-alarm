import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:shuffle_alarm/core/due_rings.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/platform/alarm_scheduler.dart';

/// An [AlarmScheduler] that gives the alarms to Android, which keeps them and
/// wakes up for them while the app is closed (task 4.2). The Android side is
/// `AlarmChannel.kt`.
///
/// Android works out the rings on its own, by the rules of `nextRing`: after
/// each ring, a restart of the phone, and a change of the time or the zone.
/// The rings that fired wait there until the app takes them, so a ring that
/// fired while the app was closed comes out of [dueRings] when it opens.
class AndroidAlarmScheduler implements AlarmScheduler {
  AndroidAlarmScheduler({this.now = DateTime.now}) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'fired') _sync();
    });
  }

  static const _channel = MethodChannel('wakemix/alarms');

  /// The time now.
  final DateTime Function() now;

  final _due = StreamController<DueRing>.broadcast(sync: true);

  /// The alarms to watch. Null until the first [watch]: before it, a ring
  /// that fired has no alarm to go with.
  List<Alarm>? _alarms;

  /// The one-time alarms that rang and are still on in [_alarms], as the app
  /// switches them off a moment later. They must not ring tomorrow.
  final _spent = <Alarm>{};
  final _scheduled = <DueRing>[];

  /// The calls to Android, one after the other.
  Future<void> _calls = Future.value();

  @override
  bool get ringsAlarms => true;

  @override
  Stream<DueRing> get dueRings => _due.stream;

  @override
  void watch(List<Alarm> alarms) {
    _alarms = List.unmodifiable(alarms);
    _spent.removeWhere((alarm) => !alarms.contains(alarm));
    _sync();
  }

  /// Takes the rings that fired, and then gives Android the alarms that are
  /// on. In this order, so that a one-time alarm that rang is not set again.
  void _sync() => _call(() async {
    if (_alarms == null) return;
    final fired = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'takeFired',
    );
    if (_due.isClosed) return;
    for (final ring in fired ?? const <Map<Object?, Object?>>[]) {
      final due = _dueRing(ring);
      if (due != null) _due.add(due);
    }
    await _channel.invokeMethod<void>('setAlarms', [
      for (final alarm in _alarms!)
        if (alarm.enabled && !_spent.contains(alarm))
          {
            'id': alarm.id,
            'hour': alarm.time.hour,
            'minute': alarm.time.minute,
            'days': [...alarm.repeatDays],
          },
    ]);
  });

  /// The ring that Android calls [fired], or null when its alarm or its snooze
  /// is gone. A snooze that fired while the app was closed is not in
  /// [_scheduled]: it comes due when the app brings it back ([schedule]).
  DueRing? _dueRing(Map<Object?, Object?> fired) {
    final id = fired['id'];
    final scheduledFor = _time(fired['scheduledFor']! as int);
    if (fired['snoozedUntil'] != null) {
      for (final ring in _scheduled) {
        if (ring.alarm.id == id &&
            ring.scheduledFor.isAtSameMomentAs(scheduledFor)) {
          _scheduled.remove(ring);
          return ring;
        }
      }
      return null;
    }
    for (final alarm in _alarms!) {
      if (alarm.id != id || !alarm.enabled) continue;
      if (alarm.repeatDays.isEmpty) _spent.add(alarm);
      return DueRing(alarm, scheduledFor: scheduledFor);
    }
    return null;
  }

  @override
  void schedule(DueRing ring) {
    _scheduled.add(ring);
    if (!ring.startsAt.isAfter(now())) {
      // Not at once: the caller first notes that it waits for this ring.
      Timer.run(() {
        if (_scheduled.remove(ring) && !_due.isClosed) _due.add(ring);
      });
      return;
    }
    _call(
      () => _channel.invokeMethod<void>('snooze', {
        ..._snooze(ring),
        // Up to the next millisecond, so that it never fires early.
        'at': (ring.startsAt.microsecondsSinceEpoch / 1000).ceil(),
      }),
    );
  }

  @override
  void cancel(DueRing ring) {
    _scheduled.remove(ring);
    _call(() => _channel.invokeMethod<void>('cancelSnooze', _snooze(ring)));
  }

  Map<String, Object> _snooze(DueRing ring) => {
    'id': ring.alarm.id,
    'scheduledFor': ring.scheduledFor.millisecondsSinceEpoch,
  };

  void _call(Future<void> Function() call) {
    _calls = _calls.then((_) async {
      if (_due.isClosed) return;
      try {
        await call();
      } on Object catch (error) {
        // The next change of the alarms tries again.
        debugPrint('Could not give the alarms to Android: $error');
      }
    });
  }

  /// Android keeps the alarms after this, and rings them.
  @override
  Future<void> dispose() async {
    _channel.setMethodCallHandler(null);
    await _due.close();
  }

  static DateTime _time(int milliseconds) =>
      DateTime.fromMillisecondsSinceEpoch(milliseconds);
}
