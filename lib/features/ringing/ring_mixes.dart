import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shuffle_alarm/core/ring_mix.dart';
import 'package:shuffle_alarm/core/snooze.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix.dart';
import 'package:shuffle_alarm/features/settings/language.dart';
import 'package:shuffle_alarm/l10n/texts.dart';
import 'package:shuffle_alarm/platform/providers.dart';

/// Gives a platform that rings without the app (`AlarmScheduler.ringsAlone`)
/// what its next rings play: Tonight's mix for the next ring, and new mixes for
/// the others (task 4.3). Again when the alarms, the sounds, Tonight's mix or
/// the language change. It does nothing on the other platforms.
///
/// While the app runs, listen to it (`ShuffleAlarmApp`).
final ringMixesProvider = FutureProvider<void>((ref) async {
  final scheduler = ref.watch(alarmSchedulerProvider);
  if (!scheduler.ringsAlone) return;
  final alarms = ref.watch(alarmsProvider).value;
  final tonight = ref.watch(tonightMixProvider);
  ref
    ..watch(storedSoundsProvider)
    ..watch(languageProvider);
  if (alarms == null || tonight.isLoading) return;
  try {
    final sounds = await ref.read(ringSoundsProvider)();
    final weights = await ref.read(weightRepositoryProvider).load();
    // A newer change does this again.
    if (!ref.mounted || sounds.isEmpty) return;
    final paths = {
      for (final stored in sounds) stored.sound.id: stored.audioPath,
    };
    final pool = [for (final stored in sounds) stored.sound];
    final plan = tonight.value?.plan;
    final random = Random();
    final mixes = {
      for (final alarm in alarms)
        if (alarm.enabled)
          alarm.id: [
            for (final ring in ringsAhead(
              alarm,
              pool,
              weights,
              random,
              plan: plan?.alarmId == alarm.id ? plan : null,
            ))
              mixOf(ring, paths),
          ],
    };
    // The audio of the person's own sounds first: a ring needs its file.
    await ref.read(soundPlayerProvider).preload({
      for (final rings in mixes.values)
        for (final clip in rings.expand((ring) => ring)) clip.audioPath,
    });
    if (!ref.mounted) return;
    scheduler.prepare(mixes, (
      channel: tr.tabAlarms,
      title: tr.alarmRinging,
      stop: tr.stop,
      snooze: tr.snoozeMinutes(defaultSnooze.inMinutes),
    ));
  } on Object catch (error) {
    // The mixes it had stay, and a ring without one plays a tone.
    debugPrint('Could not prepare the next rings: $error');
  }
});
