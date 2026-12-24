import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// Saves [alarm], and returns whether that worked.
///
/// If it fails, a message at the bottom of the screen says so: nobody should
/// go to sleep believing an alarm is set when it is not.
Future<bool> saveAlarm(BuildContext context, WidgetRef ref, Alarm alarm) =>
    _write(
      context,
      () => ref.read(alarmRepositoryProvider).save(alarm),
      failure: (error) => tr.couldNotSaveAlarm(error),
    );

/// Deletes the alarm with [id], and returns whether that worked. If it fails,
/// a message at the bottom of the screen says so.
Future<bool> deleteAlarm(BuildContext context, WidgetRef ref, String id) =>
    deleteAlarms(context, ref, [id]);

/// Deletes the alarms with [ids], as [deleteAlarm] does.
Future<bool> deleteAlarms(
  BuildContext context,
  WidgetRef ref,
  Iterable<String> ids,
) => _write(
  context,
  () => ref.read(alarmRepositoryProvider).deleteAll(ids),
  failure: (error) => tr.couldNotDeleteAlarm(error),
);

/// Deletes [alarm] without a question, and offers to bring it back.
Future<void> deleteAlarmWithUndo(
  BuildContext context,
  WidgetRef ref,
  Alarm alarm,
) async {
  final messenger = ScaffoldMessenger.of(context);
  // The row is gone by the time of Undo.
  final alarms = ref.read(alarmRepositoryProvider);
  if (!await deleteAlarm(context, ref, alarm.id)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(tr.alarmDeleted),
        persist: false,
        action: SnackBarAction(
          label: tr.undo,
          onPressed: () async {
            try {
              await alarms.save(alarm);
            } on Object catch (error) {
              messenger.showSnackBar(
                SnackBar(content: Text(tr.couldNotSaveAlarm('$error'))),
              );
            }
          },
        ),
      ),
    );
}

/// Asks whether to delete [count] alarms.
Future<bool> askToDeleteAlarms(BuildContext context, int count) async {
  final danger = WakemixColors.of(context).danger;
  final one = count == 1;
  final sure = await showDialog<bool>(
    context: context,
    animationStyle: Motion.styleOf(context),
    builder: (context) => AlertDialog(
      title: Text(
        one ? tr.deleteAlarmQuestion : tr.deleteAlarmsQuestion(count),
      ),
      content: Text(one ? tr.deleteAlarmNote : tr.deleteAlarmsNote),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(tr.cancel),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: danger),
          onPressed: () => Navigator.pop(context, true),
          child: Text(tr.delete),
        ),
      ],
    ),
  );
  return sure ?? false;
}

Future<bool> _write(
  BuildContext context,
  Future<void> Function() write, {
  required String Function(String error) failure,
}) async {
  // Taken before the wait: the page may be gone by the time it fails.
  final messenger = ScaffoldMessenger.of(context);
  try {
    await write();
    return true;
  } on Object catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(failure('$error'))));
    return false;
  }
}
