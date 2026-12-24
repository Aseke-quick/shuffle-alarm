import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/notice_card.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/features/settings/alarm_permissions.dart';
import 'package:shuffle_alarm/features/settings/alarm_permissions_screen.dart';
import 'package:shuffle_alarm/l10n/texts.dart';
import 'package:shuffle_alarm/platform/alarm_permissions.dart';

/// Says that something is not allowed, so an alarm might not ring as it should.
/// It shows while there are alarms and something is missing.
class PermissionsCard extends ConsumerWidget {
  const PermissionsCard({required this.hasAlarms, super.key});

  final bool hasAlarms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasAlarms) return const SizedBox.shrink();
    final missing = ref.watch(missingPermissionsProvider).value;
    if (missing == null || missing.isEmpty) return const SizedBox.shrink();
    if (missing.contains(AlarmPermission.newerSystem)) {
      return NoticeCard(
        icon: Icons.warning_amber_outlined,
        title: tr.alarmsNeedNewerIos,
        message: tr.alarmsNeedNewerIosExplain,
        error: true,
      );
    }
    return NoticeCard(
      icon: Icons.warning_amber_outlined,
      title: tr.alarmMayNotRing,
      message: tr.alarmMayNotRingExplain,
      error: true,
      action: WideButton(
        label: tr.fixPermissions,
        onPressed: () => unawaited(context.push(AlarmPermissionsScreen.path)),
      ),
    );
  }
}
