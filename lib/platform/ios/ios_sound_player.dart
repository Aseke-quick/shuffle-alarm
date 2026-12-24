import 'dart:async';

import 'package:flutter/services.dart';

import 'package:shuffle_alarm/platform/sound_player.dart';

/// Follows a ring that AlarmKit plays: [play] and [playTone] start no sound,
/// and complete when the clip that rings ends, so the ringing screen names it.
///
/// Outside a ring it plays nothing yet, as [SilentSoundPlayer].
class IosSoundPlayer extends SilentSoundPlayer {
  IosSoundPlayer();

  static const _channel = MethodChannel('wakemix/alarms');

  Completer<void>? _clip;

  @override
  Future<void> play(
    String asset, {
    required Duration from,
    required Duration to,
    required double volume,
  }) => _follow(to - from);

  @override
  Future<void> playTone({required Duration length, required double volume}) =>
      _follow(length);

  Future<void> _follow(Duration length) async {
    await stop();
    final clip = _clip = Completer<void>();
    if (!(await _channel.invokeMethod<bool>('isRinging') ?? false)) {
      throw const SoundBlockedException('Only a ring has sound on iOS yet');
    }
    final timer = Timer(length, () {
      if (!clip.isCompleted) clip.complete();
    });
    await clip.future;
    timer.cancel();
  }

  @override
  Future<void> stop() async {
    final clip = _clip;
    _clip = null;
    if (clip != null && !clip.isCompleted) clip.complete();
  }

  @override
  Future<void> dispose() => stop();
}
