import 'dart:io';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';
import 'package:shuffle_alarm/platform/alarm_scheduler.dart';
import 'package:shuffle_alarm/platform/android/android_alarm_permissions.dart';
import 'package:shuffle_alarm/platform/android/android_alarm_scheduler.dart';
import 'package:shuffle_alarm/platform/android/android_sound_player.dart';
import 'package:shuffle_alarm/platform/screen_wake_lock.dart';
import 'package:shuffle_alarm/platform/sound_player.dart';
import 'package:shuffle_alarm/platform/system_notifications.dart';

// Every platform but the web, and the Dart VM of the tests. Android rings
// (Phase 4); on iOS and the desktop nothing rings until Phases 5 and 6.

AlarmScheduler createAlarmScheduler() =>
    Platform.isAndroid ? AndroidAlarmScheduler() : const IdleAlarmScheduler();

SoundPlayer createSoundPlayer() =>
    Platform.isAndroid ? AndroidSoundPlayer() : const SilentSoundPlayer();

AlarmPermissions createAlarmPermissions() =>
    Platform.isAndroid ? AndroidAlarmPermissions() : const NoAlarmPermissions();

ScreenWakeLock createScreenWakeLock() => const NoScreenWakeLock();

SystemNotifications createSystemNotifications() =>
    const NoSystemNotifications();
