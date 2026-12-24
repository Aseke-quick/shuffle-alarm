import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/core/clip_rule.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/ids.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/data/user_song_repository.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/l10n/texts.dart';
import 'package:shuffle_alarm/platform/providers.dart';
import 'package:shuffle_alarm/platform/sound_player.dart';
import 'package:shuffle_alarm/platform/voice_recorder.dart';

/// The genre every voice message gets.
const voiceGenre = 'voice messages';

/// Opens the sheet that records one voice message.
Future<void> showRecordVoiceSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const RecordVoiceSheet(),
    );

/// Records a voice message of up to 30 s, plays it back, names it, saves it.
/// The microphone is asked for only after the person taps Record, under the
/// text that says why. The audio stays on the device.
class RecordVoiceSheet extends ConsumerStatefulWidget {
  const RecordVoiceSheet({super.key});

  @override
  ConsumerState<RecordVoiceSheet> createState() => _RecordVoiceSheetState();
}

class _RecordVoiceSheetState extends ConsumerState<RecordVoiceSheet> {
  static const _draftPath = '${userAudioPrefix}voice-draft';

  final _name = TextEditingController();
  late final VoiceRecorder _recorder = ref.read(voiceRecorderProvider);
  late final SoundPlayer _player = ref.read(soundPlayerProvider);
  Timer? _ticker;
  final _clock = Stopwatch();
  bool _recording = false;
  bool _noMic = false;
  bool _tooShort = false;
  bool _blocked = false;
  bool _playing = false;
  int _playRequest = 0;
  Uint8List? _bytes;
  Duration _length = Duration.zero;

  @override
  void dispose() {
    _ticker?.cancel();
    if (_recording) unawaited(_recorder.cancel());
    // Only what this sheet plays: it may close without having read the player.
    if (_playing) unawaited(_player.stop());
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    await _stopPlayback();
    final ok = await _recorder.start();
    if (!mounted) {
      if (ok) unawaited(_recorder.cancel());
      return;
    }
    if (!ok) {
      setState(() => _noMic = true);
      return;
    }
    _clock
      ..reset()
      ..start();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (_clock.elapsed >= ClipWindow.maxLength) {
        unawaited(_finish());
      } else {
        setState(() {});
      }
    });
    setState(() {
      _recording = true;
      _noMic = false;
      _tooShort = false;
      _bytes = null;
    });
  }

  Future<void> _finish() async {
    if (!_recording) return;
    _ticker?.cancel();
    _clock.stop();
    _recording = false;
    final recording = await _recorder.stop();
    if (!mounted) return;
    if (recording == null ||
        recording.length < const Duration(milliseconds: 300)) {
      setState(() => _tooShort = true);
      return;
    }
    final length = await _player.addAudio(_draftPath, recording.bytes);
    if (!mounted) return;
    setState(() {
      _bytes = recording.bytes;
      _length = length ?? recording.length;
      _tooShort = false;
    });
  }

  Future<void> _stopPlayback() async {
    _playRequest++;
    if (_playing) setState(() => _playing = false);
    await _player.stop();
  }

  Future<void> _play() async {
    if (_playing) {
      await _stopPlayback();
      return;
    }
    final request = ++_playRequest;
    setState(() {
      _playing = true;
      _blocked = false;
    });
    try {
      await _player.unlock();
      await _player.play(
        _draftPath,
        from: Duration.zero,
        to: _length > ClipWindow.maxLength ? ClipWindow.maxLength : _length,
        volume: 1,
      );
    } on SoundBlockedException {
      if (mounted && request == _playRequest) setState(() => _blocked = true);
    } on Object {
      if (mounted && request == _playRequest) setState(() => _tooShort = true);
    }
    if (mounted && request == _playRequest) setState(() => _playing = false);
  }

  Future<void> _save() async {
    final bytes = _bytes;
    final title = _name.text.trim();
    if (bytes == null || title.isEmpty) return;
    await _stopPlayback();
    final id = newId();
    final sound = Sound(
      id: id,
      title: title,
      source: SoundSource.voice,
      genre: voiceGenre,
      intensity: 2,
      duration: _length,
    );
    await ref
        .read(userSongRepositoryProvider)
        .add(StoredSound(sound, audioPath: userAudioPath(id)), bytes);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasClip = _bytes != null;
    return Padding(
      padding: EdgeInsets.only(
        left: Space.s16,
        right: Space.s16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + Space.s16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.addVoice, style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.s8),
            Text(tr.voiceHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: Space.s16),
            if (_recording) ...[
              Text(
                tr.voiceRecordingTime(clipStartText(_clock.elapsed)),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: Space.s8),
              WideButton(
                label: tr.stopRecording,
                icon: Icons.stop,
                onPressed: _finish,
              ),
            ] else
              WideButton.secondary(
                label: hasClip ? tr.recordAgain : tr.startRecording,
                icon: Icons.mic,
                onPressed: _start,
              ),
            if (_noMic || _tooShort) ...[
              const SizedBox(height: Space.s8),
              Text(
                _noMic ? tr.voiceNoMic : tr.voiceTooShort,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (hasClip && !_recording) ...[
              const SizedBox(height: Space.s16),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: tr.voiceName),
                onChanged: (_) => setState(() {}),
              ),
              if (_blocked) ...[
                const SizedBox(height: Space.s8),
                Text(tr.songSoundBlocked, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: Space.s16),
              Row(
                children: [
                  Expanded(
                    child: WideButton.secondary(
                      label: _playing ? tr.stopPreview : tr.previewPart,
                      icon: _playing ? Icons.stop : Icons.play_arrow,
                      onPressed: _play,
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: WideButton(
                      label: tr.saveVoice,
                      onPressed: _name.text.trim().isEmpty ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
