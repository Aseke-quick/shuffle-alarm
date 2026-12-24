import 'dart:io';

import 'package:shuffle_alarm/platform/alarm_permissions.dart';
import 'package:shuffle_alarm/platform/alarm_scheduler.dart';
import 'package:shuffle_alarm/platform/android/android_alarm_permissions.dart';
import 'package:shuffle_alarm/platform/android/android_alarm_scheduler.dart';
import 'package:shuffle_alarm/platform/android/android_sound_player.dart';
import 'package:shuffle_alarm/platform/ios/ios_alarm_permissions.dart';
import 'package:shuffle_alarm/platform/ios/ios_alarm_scheduler.dart';
import 'package:shuffle_alarm/platform/ios/ios_sound_player.dart';
import 'package:shuffle_alarm/platform/screen_wake_lock.dart';
import 'package:shuffle_alarm/platform/sound_player.dart';
import 'package:shuffle_alarm/platform/system_notifications.dart';

// Every platform but the web, and the Dart VM of the tests. Android and iOS
// ring (Phases 4 and 5); on the desktop nothing rings until Phase 6.

AlarmScheduler createAlarmScheduler() => Platform.isAndroid
    ? AndroidAlarmScheduler()
    : Platform.isIOS
    ? IosAlarmScheduler()
    : const IdleAlarmScheduler();

SoundPlayer createSoundPlayer() => Platform.isAndroid
    ? AndroidSoundPlayer()
    : Platform.isIOS
    ? IosSoundPlayer()
    : const SilentSoundPlayer();

AlarmPermissions createAlarmPermissions() => Platform.isAndroid
    ? AndroidAlarmPermissions()
    : Platform.isIOS
    ? IosAlarmPermissions()
    : const NoAlarmPermissions();

ScreenWakeLock createScreenWakeLock() => const NoScreenWakeLock();

SystemNotifications createSystemNotifications() =>
    const NoSystemNotifications();
