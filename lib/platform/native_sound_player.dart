import 'package:flutter/services.dart';

import 'package:shuffle_alarm/platform/sound_player.dart';

/// A [SoundPlayer] that plays through the phone's own code over a channel:
/// `SoundChannel.kt` on Android, `SoundChannel.swift` on iOS.
///
/// While an alarm rings, the phone plays the ring on its own, with or without
/// the app: [play] and [playTone] then start nothing, and complete when the
/// clip that rings ends, and [stop] does not stop the ring
/// (`AlarmScheduler.ended` does).
///
/// The person's own sounds are in the database, which that code cannot read
/// while the app is closed. So each has a copy in the app's private storage,
/// which goes when the sound leaves the mixes.
class NativeSoundPlayer implements SoundPlayer {
  NativeSoundPlayer();

  static const _channel = MethodChannel('wakemix/sound');

  /// What `userAudioPrefix` says, which belongs to the data layer.
  static const _userPrefix = 'user:';

  UserAudioLoader? _loader;

  @override
  void useUserAudio(UserAudioLoader? loader) => _loader = loader;

  @override
  Future<Duration?> addAudio(String audioPath, Uint8List bytes) async {
    final length = await _channel.invokeMethod<int>('addAudio', {
      'path': audioPath,
      'bytes': bytes,
    });
    return length == null ? null : Duration(milliseconds: length);
  }

  @override
  bool get playsSounds => true;

  @override
  bool get needsUnlock => false;

  @override
  Future<bool> unlock() async => true;

  /// Copies the person's own sounds of [assets] that have no copy yet. The
  /// others are in the app, and start at once.
  @override
  Future<void> preload(Iterable<String> assets) async {
    final own = {
      for (final path in assets)
        if (path.startsWith(_userPrefix)) path,
    };
    if (own.isEmpty) return;
    final missing = await _channel.invokeListMethod<String>('missingAudio', [
      ...own,
    ]);
    for (final path in missing ?? const <String>[]) {
      final bytes = await _loader?.call(path);
      if (bytes != null) await addAudio(path, bytes);
    }
  }

  @override
  Future<void> play(
    String asset, {
    required Duration from,
    required Duration to,
    required double volume,
  }) async {
    await preload([asset]);
    await _channel.invokeMethod<void>('play', {
      'path': asset,
      'from': from.inMilliseconds,
      'to': to.inMilliseconds,
      'volume': volume,
    });
  }

  /// An empty path is the tone. On iOS only a ring has one: AlarmKit plays its
  /// default sound.
  @override
  Future<void> playTone({required Duration length, required double volume}) =>
      _channel.invokeMethod<void>('play', {
        'path': '',
        'from': 0,
        'to': length.inMilliseconds,
        'volume': volume,
      });

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<void> dispose() => stop();
}
