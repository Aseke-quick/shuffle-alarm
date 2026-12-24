import 'package:meta/meta.dart';

import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/next_ring.dart';

/// A ring of [alarm] that is due: the alarm was set to ring at
/// [scheduledFor], and the time of this ring, [startsAt], has come.
@immutable
class DueRing {
  /// A first ring starts at [scheduledFor]. A ring after Snooze gets its own
  /// [startsAt] and [snoozedSoundId] (`ringAfterSnooze`).
  const DueRing(
    this.alarm, {
    required this.scheduledFor,
    DateTime? startsAt,
    this.snoozedSoundId,
    this.soundIds = const [],
    this.stoppedAt,
    this.snoozedAt,
  }) : startsAt = startsAt ?? scheduledFor;

  final Alarm alarm;

  /// When the alarm was set to ring. The rings after a Snooze keep this time.
  /// A check that comes late, such as in a background tab, finds the ring
  /// after [startsAt].
  final DateTime scheduledFor;

  /// When this ring starts, which its time cap counts from: [scheduledFor],
  /// or the end of the snooze.
  final DateTime startsAt;

  /// The `Sound.id` of the sound that played at the Snooze before this ring,
  /// or null for a first ring.
  final String? snoozedSoundId;

  /// The `Sound.id`s this ring plays, in play order, when the platform plays
  /// it on its own, as Android does (task 4.3). Empty: the app chooses.
  final List<String> soundIds;

  /// When it was stopped without the app: on the lock screen of an iPhone, or
  /// on Android's notification before the first unlock after a restart. Null:
  /// it was not.
  final DateTime? stoppedAt;

  /// When Snooze was tapped without the app: on the lock screen of an iPhone.
  /// The platform then rings again by itself, `defaultSnooze` later.
  final DateTime? snoozedAt;

  /// Whether it is over: it was stopped or snoozed without the app.
  bool get endedOutside => stoppedAt != null || snoozedAt != null;

  /// Whether [other] is this ring: the same alarm, set for the same time, and
  /// the same start, to the millisecond, as a platform keeps it. What is known
  /// about the ring can differ.
  bool isSameRing(DueRing other) =>
      other.alarm.id == alarm.id &&
      other.scheduledFor.isAtSameMomentAs(scheduledFor) &&
      other.startsAt.difference(startsAt).abs() <
          const Duration(milliseconds: 1);

  @override
  bool operator ==(Object other) =>
      other is DueRing &&
      other.alarm == alarm &&
      other.scheduledFor == scheduledFor &&
      other.startsAt == startsAt &&
      other.snoozedSoundId == snoozedSoundId &&
      _sameList(other.soundIds, soundIds) &&
      other.stoppedAt == stoppedAt &&
      other.snoozedAt == snoozedAt;

  @override
  int get hashCode => Object.hash(
    alarm,
    scheduledFor,
    startsAt,
    snoozedSoundId,
    Object.hashAll(soundIds),
    stoppedAt,
    snoozedAt,
  );

  @override
  String toString() =>
      'DueRing(${alarm.id}, scheduledFor: $scheduledFor, startsAt: $startsAt, '
      'snoozedSoundId: $snoozedSoundId, soundIds: $soundIds, '
      'stoppedAt: $stoppedAt, snoozedAt: $snoozedAt)';
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The rings that came due after [since] and at [now] or before: for each
/// alarm of [alarms] that is on, its last ring in that time ([nextRing]).
/// Earliest first, then by alarm id.
///
/// A scheduler checks the clock again and again, each time with the time of
/// its check before as [since], so each ring comes due once, also when a
/// check comes late, such as in a background tab or after the device slept.
/// An alarm that would have rung more than once in that time, such as a
/// daily alarm while the device slept for two days, comes due for its last
/// ring only.
///
/// Nothing comes due when [now] is not after [since], such as when the
/// clock was set back.
List<DueRing> dueRings(
  Iterable<Alarm> alarms, {
  required DateTime since,
  required DateTime now,
}) {
  if (!now.isAfter(since)) return const [];
  final due = <DueRing>[];
  for (final alarm in alarms) {
    var ring = nextRing(alarm, since);
    if (ring == null || ring.isAfter(now)) continue;
    for (
      var next = nextRing(alarm, ring);
      next != null && !next.isAfter(now);
      next = nextRing(alarm, next)
    ) {
      ring = next;
    }
    due.add(DueRing(alarm, scheduledFor: ring!));
  }
  return due..sort((a, b) {
    final byTime = a.scheduledFor.compareTo(b.scheduledFor);
    return byTime != 0 ? byTime : a.alarm.id.compareTo(b.alarm.id);
  });
}
