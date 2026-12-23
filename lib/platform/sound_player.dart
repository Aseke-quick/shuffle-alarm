import 'dart:typed_data';

/// Plays the sounds of a ring. Each platform has its own way (`CLAUDE.md`),
/// and the app reaches it only through this interface.
/// Reads the audio file of an imported song, given its `audioPath`
/// (`user:<id>`); null if there is none.
typedef UserAudioLoader = Future<Uint8List?> Function(String audioPath);

abstract interface class SoundPlayer {
  /// Where the player reads the audio of an imported song (an `audioPath`
  /// that starts with `user:`) from. Without it such a path cannot play.
  void useUserAudio(UserAudioLoader? loader);

  /// Reads [bytes], an audio file the user picked, as the sound at
  /// [audioPath], and returns how long it is; null if the player cannot read
  /// the file. [play] can then play [audioPath] at once. It lets the import
  /// screen measure and preview a file before it is saved.
  Future<Duration?> addAudio(String audioPath, Uint8List bytes);

  /// Whether this platform plays sounds yet: the web version and Android. iOS
  /// and the desktop follow in Phases 5 and 6.
  bool get playsSounds;

  /// Whether sounds can play only after a tap runs [unlock]: in a browser,
  /// until a tap unlocks the sound of the page.
  bool get needsUnlock;

  /// Unlocks the sound, so it can play later without a tap. Call it from a
  /// tap, such as on "Arm alarms". Returns whether sound can play now.
  Future<bool> unlock();

  /// Loads the sounds at [assets] ahead, so they start without a gap.
  Future<void> preload(Iterable<String> assets);

  /// Plays the part from [from] to [to] of the sound at [asset], an asset
  /// path such as `assets/library/lo-fi/warm-tape.wav`, at [volume] from 0
  /// to 1. Completes when it ends, or when [stop] or a newer sound ends it,
  /// also before it started, such as while its file still loads.
  ///
  /// Throws a [SoundBlockedException] when the platform does not let it
  /// play, such as a browser before a tap. Throws another error when the
  /// sound cannot be read, or not in a moment, such as a file that still loads
  /// on a slow network: a ring must not wait for it in silence.
  Future<void> play(
    String asset, {
    required Duration from,
    required Duration to,
    required double volume,
  });

  /// Plays a tone of [length] that needs no file and no network, at [volume]
  /// from 0 to 1, for a ring that has no sound it can read. Completes when it
  /// ends, or when [stop] or a newer sound ends it.
  ///
  /// Throws a [SoundBlockedException] when the platform does not let it play.
  Future<void> playTone({required Duration length, required double volume});

  /// Stops the sound that plays, if any.
  Future<void> stop();

  /// Stops for good.
  Future<void> dispose();
}

/// The platform does not let a sound play, such as a browser before a tap
/// unlocked the sound of the page.
class SoundBlockedException implements Exception {
  const SoundBlockedException([this.message = 'Sound is blocked']);

  final String message;

  @override
  String toString() => 'SoundBlockedException: $message';
}

/// The player of a platform that does not play sounds yet.
class SilentSoundPlayer implements SoundPlayer {
  const SilentSoundPlayer();

  @override
  void useUserAudio(UserAudioLoader? loader) {}

  @override
  Future<Duration?> addAudio(String audioPath, Uint8List bytes) async => null;

  @override
  bool get playsSounds => false;

  @override
  bool get needsUnlock => false;

  @override
  Future<bool> unlock() async => false;

  @override
  Future<void> preload(Iterable<String> assets) async {}

  @override
  Future<void> play(
    String asset, {
    required Duration from,
    required Duration to,
    required double volume,
  }) => throw const SoundBlockedException('This platform plays no sound yet');

  @override
  Future<void> playTone({required Duration length, required double volume}) =>
      throw const SoundBlockedException('This platform plays no sound yet');

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
