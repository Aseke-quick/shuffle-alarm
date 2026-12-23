/// What the person must allow so that an alarm can ring reliably.
enum AlarmPermission {
  /// Without it, the ringing screen cannot open.
  notifications,

  /// Without it, Android may ring late.
  exactAlarms,

  /// Without it, the ringing screen does not open over the lock screen.
  fullScreen,
}

/// The permissions of the platform's alarms. Only Android has them.
abstract interface class AlarmPermissions {
  /// Whether this platform has permissions to ask for.
  bool get supported;

  /// What is not allowed now. The person can change it at any time.
  Future<Set<AlarmPermission>> missing();

  /// Asks for [permission], or opens the system setting that allows it. The
  /// answer is known when the app is in front again: read [missing] then.
  Future<void> request(AlarmPermission permission);

  /// Opens the system's battery settings, where the person can let the app run.
  Future<void> openBatterySettings();
}

/// A platform whose alarms need no permission.
class NoAlarmPermissions implements AlarmPermissions {
  const NoAlarmPermissions();

  @override
  bool get supported => false;

  @override
  Future<Set<AlarmPermission>> missing() async => const {};

  @override
  Future<void> request(AlarmPermission permission) async {}

  @override
  Future<void> openBatterySettings() async {}
}
