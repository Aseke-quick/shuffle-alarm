import 'package:flutter/services.dart';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';

/// The permission of AlarmKit, through `AlarmChannel.swift`.
class IosAlarmPermissions implements AlarmPermissions {
  IosAlarmPermissions();

  static const _channel = MethodChannel('wakemix/permissions');

  @override
  bool get supported => true;

  @override
  List<AlarmPermission> get asks => const [AlarmPermission.alarms];

  @override
  bool get hasBatterySettings => false;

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
  Future<void> openBatterySettings() async {}
}
