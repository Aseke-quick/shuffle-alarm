import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/notice_card.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/settings/alarm_permissions.dart';
import 'package:shuffle_alarm/features/settings/settings_screen.dart';
import 'package:shuffle_alarm/l10n/texts.dart';
import 'package:shuffle_alarm/platform/alarm_permissions.dart';
import 'package:shuffle_alarm/platform/providers.dart';

/// Explains each permission the alarms need and asks for it. Nothing is asked
/// without a tap, and "Not now" always leaves.
class AlarmPermissionsScreen extends ConsumerWidget {
  const AlarmPermissionsScreen({super.key});

  static const path = '/alarm-permissions';

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(SettingsScreen.path);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = ref.watch(missingPermissionsProvider).value;
    final permissions = ref.read(alarmPermissionsProvider);
    final theme = Theme.of(context);

    Widget item(
      AlarmPermission permission,
      IconData icon,
      String title,
      String message,
    ) {
      final needed = missing?.contains(permission) ?? false;
      return NoticeCard(
        icon: needed ? icon : Icons.check_circle_outline,
        title: title,
        message: message,
        detail: needed ? null : tr.permissionAllowed,
        action: needed
            ? WideButton(
                label: tr.permissionAllow,
                onPressed: () => unawaited(permissions.request(permission)),
              )
            : null,
      );
    }

    return PageScaffold(
      appBar: ContentAppBar(title: Text(tr.alarmPermissions)),
      body: ContentWidth(
        child: missing == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(Layout.gutter),
                    child: Text(
                      tr.alarmPermissionsIntro,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  item(
                    AlarmPermission.notifications,
                    Icons.notifications_outlined,
                    tr.permissionNotifications,
                    tr.permissionNotificationsExplain,
                  ),
                  item(
                    AlarmPermission.exactAlarms,
                    Icons.schedule,
                    tr.permissionExactAlarms,
                    tr.permissionExactAlarmsExplain,
                  ),
                  item(
                    AlarmPermission.fullScreen,
                    Icons.fullscreen,
                    tr.permissionFullScreen,
                    tr.permissionFullScreenExplain,
                  ),
                  NoticeCard(
                    icon: Icons.battery_saver_outlined,
                    title: tr.permissionBattery,
                    message: tr.permissionBatteryExplain,
                    action: WideButton.secondary(
                      label: tr.openSettings,
                      onPressed: () =>
                          unawaited(permissions.openBatterySettings()),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                ],
              ),
      ),
      bottomNavigationBar: BottomAction(
        child: WideButton.secondary(
          label: missing?.isEmpty ?? false ? tr.back : tr.notNow,
          onPressed: () => _leave(context),
        ),
      ),
    );
  }
}
