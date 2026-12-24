import 'package:shuffle_alarm/platform/native_alarm_scheduler.dart';

/// The alarms on an iPhone with iOS 26 or later: AlarmKit rings them, also
/// while the app is closed or the phone is on silent (docs/DECISIONS.md, 5.1
/// and 5.2). The iOS side is `AlarmChannel.swift`.
///
/// On an older iOS nothing rings, and `IosAlarmPermissions` says so.
class IosAlarmScheduler extends NativeAlarmScheduler {
  IosAlarmScheduler({super.now});
}
