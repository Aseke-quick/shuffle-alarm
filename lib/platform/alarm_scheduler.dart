import 'package:shuffle_alarm/core/due_rings.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/ring_mix.dart';

/// The texts of the notification that a ring shows without the app, in the
/// language of the app.
typedef RingTexts = ({
  String channel,
  String title,
  String stop,
  String snooze,
});

/// Tells when an alarm is due to ring. Each platform has its own way
/// (`CLAUDE.md`), and the app reaches it only through this interface.
abstract interface class AlarmScheduler {
  /// Whether alarms come due on this platform yet: the web version,
  /// Android and iOS. The desktop follows in Phase 6.
  bool get ringsAlarms;

  /// Whether the platform plays the rings on its own, also while the app is
  /// closed, as Android (task 4.3) and iOS (task 5.2) do. It then needs
  /// [prepare] and [ended],
  /// and its [dueRings] say which sounds play (`DueRing.soundIds`).
  bool get ringsAlone;

  /// Watches [alarms] from now on, instead of the alarms it watched before.
  void watch(List<Alarm> alarms);

  /// Each ring that comes due, once.
  Stream<DueRing> get dueRings;

  /// Rings [ring] when its time comes, [DueRing.startsAt], such as a ring
  /// after Snooze: it comes out of [dueRings] once. Where the platform
  /// [ringsAlone], it plays [mix].
  void schedule(DueRing ring, {List<MixClip> mix = const []});

  /// Forgets [ring], if it was given to [schedule] and has not come due.
  void cancel(DueRing ring);

  /// Gives a platform that [ringsAlone] the next mixes of each alarm, by its
  /// id, and the [texts] of its notification.
  void prepare(Map<String, List<List<MixClip>>> mixes, RingTexts texts);

  /// Tells a platform that [ringsAlone] that [ring] is over: a Stop, a Snooze
  /// or its time cap.
  void ended(DueRing ring);

  /// Stops watching for good.
  Future<void> dispose();
}

/// The scheduler of a platform where alarms do not ring yet: it watches
/// nothing, and nothing comes due.
class IdleAlarmScheduler implements AlarmScheduler {
  const IdleAlarmScheduler();

  @override
  bool get ringsAlarms => false;

  @override
  bool get ringsAlone => false;

  @override
  void watch(List<Alarm> alarms) {}

  @override
  Stream<DueRing> get dueRings => const Stream.empty();

  @override
  void schedule(DueRing ring, {List<MixClip> mix = const []}) {}

  @override
  void cancel(DueRing ring) {}

  @override
  void prepare(Map<String, List<List<MixClip>>> mixes, RingTexts texts) {}

  @override
  void ended(DueRing ring) {}

  @override
  Future<void> dispose() async {}
}
