import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:shuffle_alarm/core/due_rings.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/ring_mix.dart';
import 'package:shuffle_alarm/platform/alarm_scheduler.dart';

/// An [AlarmScheduler] that gives the alarms to Android, which keeps them and
/// wakes up for them while the app is closed (task 4.2), and plays them
/// (task 4.3). The Android side is `AlarmChannel.kt`.
///
/// Android works out the rings on its own, by the rules of `nextRing`: after
/// each ring, a restart of the phone, and a change of the time or the zone.
/// The rings that fired wait there until the app takes them, so a ring that
/// fired while the app was closed comes out of [dueRings] when it opens. So
/// does the ring that rings now, also when an earlier run of the app took it.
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
  bool get ringsAlone => true;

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
    try {
      final fired = await _channel.invokeListMethod<Map<Object?, Object?>>(
        'takeFired',
      );
      fired?.forEach(_tell);
    } finally {
      _tellLateSnoozes();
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

  /// Tells about the ring that Android calls [fired], unless its alarm is
  /// gone, or is off and nothing rings. A ring that rings without an alarm
  /// ends: nobody could stop it.
  void _tell(Map<Object?, Object?> fired) {
    final id = fired['id'];
    final rings = fired['ringing']! as bool;
    final alarm = _alarms!.where((alarm) => alarm.id == id).firstOrNull;
    if (alarm == null) {
      if (rings) {
        unawaited(
          _channel.invokeMethod<void>('endRing', {
            'id': id,
            'scheduledFor': fired['scheduledFor'],
          }),
        );
      }
      return;
    }
    final snoozedSoundId = fired['snoozedSoundId'] as String?;
    final scheduledFor = _time(fired['scheduledFor'])!;
    DueRing? known;
    if (snoozedSoundId != null) {
      known = _scheduled
          .where(
            (ring) =>
                ring.alarm.id == id &&
                ring.scheduledFor.isAtSameMomentAs(scheduledFor),
          )
          .firstOrNull;
      // The app brings an old snooze back from its log (schedule).
      if (known == null && !rings) return;
      _scheduled.remove(known);
    } else {
      if (!alarm.enabled && !rings) return;
      if (alarm.enabled && alarm.repeatDays.isEmpty) _spent.add(alarm);
    }
    _add(
      DueRing(
        known?.alarm ?? alarm,
        scheduledFor: scheduledFor,
        startsAt: known?.startsAt ?? _time(fired['startsAt']),
        snoozedSoundId: snoozedSoundId,
        soundIds: (fired['soundIds']! as List<Object?>).cast(),
        stoppedAt: _time(fired['stoppedAt']),
      ),
    );
  }

  /// Tells about each snooze that is over and that Android did not tell about,
  /// such as one that ended while the phone was off.
  void _tellLateSnoozes() {
    final late = [
      for (final ring in _scheduled)
        if (!ring.startsAt.isAfter(now())) ring,
    ];
    _scheduled.removeWhere(late.contains);
    late.forEach(_add);
  }

  void _add(DueRing ring) {
    if (!_due.isClosed) _due.add(ring);
  }

  @override
  void schedule(DueRing ring, {List<MixClip> mix = const []}) {
    _scheduled.add(ring);
    if (!ring.startsAt.isAfter(now())) {
      // Not at once: the caller first notes that it waits for this ring, and
      // Android may ring it now.
      _sync();
      return;
    }
    // A snooze that comes back from the log: Android has it already, with its
    // mix.
    if (mix.isEmpty) return;
    _call(
      () => _channel.invokeMethod<void>('snooze', {
        ..._ring(ring),
        // Up to the next millisecond, so that it never fires early.
        'at': (ring.startsAt.microsecondsSinceEpoch / 1000).ceil(),
        'soundId': ring.snoozedSoundId,
        'mix': _mix(mix),
      }),
    );
  }

  @override
  void cancel(DueRing ring) {
    _scheduled.remove(ring);
    _call(() => _channel.invokeMethod<void>('cancelSnooze', _ring(ring)));
  }

  @override
  void prepare(Map<String, List<List<MixClip>>> mixes, RingTexts texts) =>
      _call(
        () => _channel.invokeMethod<void>('setMixes', {
          'mixes': {
            for (final MapEntry(key: id, value: rings) in mixes.entries)
              id: [for (final ring in rings) _mix(ring)],
          },
          'channel': texts.channel,
          'title': texts.title,
          'stop': texts.stop,
        }),
      );

  @override
  void ended(DueRing ring) =>
      _call(() => _channel.invokeMethod<void>('endRing', _ring(ring)));

  static Map<String, Object?> _ring(DueRing ring) => {
    'id': ring.alarm.id,
    'scheduledFor': ring.scheduledFor.millisecondsSinceEpoch,
  };

  static List<Object?> _mix(List<MixClip> mix) => [
    for (final clip in mix)
      [
        clip.soundId,
        clip.audioPath,
        clip.from.inMilliseconds,
        clip.to.inMilliseconds,
        clip.volume,
      ],
  ];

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

  static DateTime? _time(Object? milliseconds) => milliseconds == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(milliseconds as int);
}
