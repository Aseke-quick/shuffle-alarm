import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'package:shuffle_alarm/core/wav.dart';

/// A recorded voice message: a WAV file and how long it is.
typedef VoiceRecording = ({Uint8List bytes, Duration length});

/// Records a voice message from the microphone. The audio stays in memory
/// until the app saves it on the device; it is never uploaded.
abstract interface class VoiceRecorder {
  /// Starts recording. Returns false when the microphone is not allowed, or
  /// not there. The first call makes the system ask for permission, so call it
  /// after the screen that explains why.
  Future<bool> start();

  /// Stops and returns what was recorded, or null if nothing was.
  Future<VoiceRecording?> stop();

  /// Stops and drops what was recorded.
  Future<void> cancel();

  /// Releases the microphone.
  Future<void> dispose();
}

/// The [VoiceRecorder] on every platform, over the `record` package: it reads
/// the microphone as PCM, which [wavFromPcm16] wraps, so no file is needed.
class DeviceVoiceRecorder implements VoiceRecorder {
  static const _sampleRate = 22050;

  final _recorder = AudioRecorder();
  final _pcm = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _subscription;

  @override
  Future<bool> start() async {
    try {
      if (!await _recorder.hasPermission()) return false;
      _pcm.clear();
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ),
      );
      _subscription = stream.listen(_pcm.add);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<VoiceRecording?> stop() async {
    await _recorder.stop();
    await _subscription?.cancel();
    _subscription = null;
    final pcm = _pcm.takeBytes();
    if (pcm.isEmpty) return null;
    return (
      bytes: wavFromPcm16(pcm, sampleRate: _sampleRate),
      length: pcm16Duration(pcm.length, sampleRate: _sampleRate),
    );
  }

  @override
  Future<void> cancel() async {
    await stop();
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _recorder.dispose();
  }
}
