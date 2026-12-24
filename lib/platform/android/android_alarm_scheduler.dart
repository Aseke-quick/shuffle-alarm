import 'package:shuffle_alarm/platform/native_alarm_scheduler.dart';

/// The alarms on Android, which wakes up for them while the app is closed
/// (task 4.2), and plays them (task 4.3). The Android side is
/// `AlarmChannel.kt`.
///
/// Android works out the rings on its own, by the rules of `nextRing`: after
/// each ring, a restart of the phone, and a change of the time or the zone.
class AndroidAlarmScheduler extends NativeAlarmScheduler {
  AndroidAlarmScheduler({super.now});
}
