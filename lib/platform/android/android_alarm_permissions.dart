import 'package:flutter/services.dart';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';

/// The permissions through `PermissionChannel.kt`.
class AndroidAlarmPermissions implements AlarmPermissions {
  AndroidAlarmPermissions();

  static const _channel = MethodChannel('wakemix/permissions');

  @override
  bool get supported => true;

  @override
  List<AlarmPermission> get asks => const [
    AlarmPermission.notifications,
    AlarmPermission.exactAlarms,
    AlarmPermission.fullScreen,
  ];

  @override
  bool get hasBatterySettings => true;

  @override
  Future<Set<AlarmPermission>> missing() async {
    final names = await _channel.invokeListMethod<String>('missing');
    return {
      for (final name in names ?? const <String>[])
        AlarmPermission.values.byName(name),
    };
  }

  @override
  Future<void> request(AlarmPermission permission) =>
      _channel.invokeMethod<void>('request', permission.name);

  @override
  Future<void> openBatterySettings() => _channel.invokeMethod<void>('battery');
}
