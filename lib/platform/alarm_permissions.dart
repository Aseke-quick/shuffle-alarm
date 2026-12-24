/// What the person must allow so that an alarm can ring reliably.
enum AlarmPermission {
  /// iOS: without it, no alarm rings.
  alarms,

  /// Not a permission but a newer system: before iOS 26, no app can ring an
  /// alarm on time.
  newerSystem,

  /// Without it, the ringing screen cannot open.
  notifications,

  /// Without it, Android may ring late.
  exactAlarms,

  /// Without it, the ringing screen does not open over the lock screen.
  fullScreen,
}

/// The permissions of the platform's alarms. Android and iOS have them.
abstract interface class AlarmPermissions {
  /// Whether this platform has permissions to ask for.
  bool get supported;

  /// The permissions it can ask for, in the order of the screen.
  List<AlarmPermission> get asks;

  /// Whether [openBatterySettings] opens anything.
  bool get hasBatterySettings;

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
  List<AlarmPermission> get asks => const [];

  @override
  bool get hasBatterySettings => false;

  @override
  Future<Set<AlarmPermission>> missing() async => const {};

  @override
  Future<void> request(AlarmPermission permission) async {}

  @override
  Future<void> openBatterySettings() async {}
}
