import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';
import 'package:shuffle_alarm/platform/providers.dart';

/// What the alarms miss. It reads again each time the app comes back to the
/// front, as the person allows it in a system dialog or a system setting.
final missingPermissionsProvider =
    AsyncNotifierProvider<MissingPermissions, Set<AlarmPermission>>(
      MissingPermissions.new,
    );

class MissingPermissions extends AsyncNotifier<Set<AlarmPermission>> {
  @override
  Future<Set<AlarmPermission>> build() {
    final permissions = ref.watch(alarmPermissionsProvider);
    if (permissions.supported) {
      final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
      ref.onDispose(listener.dispose);
    }
    return permissions.missing();
  }
}
