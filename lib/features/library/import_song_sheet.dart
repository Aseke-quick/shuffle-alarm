import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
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

/// The genre every imported song gets, so an alarm can play them as a group.
const mySongsGenre = 'my songs';

/// A file the user picked: its name and its content.
typedef PickedSong = ({String name, Uint8List bytes});

/// Asks the user for a song file; null if they cancel. A provider, so a test
/// can answer without a file dialog.
final songPickerProvider = Provider<Future<PickedSong?> Function()>(
  (ref) => () async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'm4a', 'wav'],
    );
    if (file == null) return null;
    return (name: file.name, bytes: await file.readAsBytes());
  },
);

/// Opens the sheet that imports one song.
Future<void> showImportSongSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const ImportSongSheet(),
    );

/// Imports a song in a few steps: choose a file, pick the 30-s part with a
/// start slider, listen to it, name it, save. The file is kept in the
/// browser's database or the device's, and never uploaded.
class ImportSongSheet extends ConsumerStatefulWidget {
  const ImportSongSheet({super.key});

  @override
  ConsumerState<ImportSongSheet> createState() => _ImportSongSheetState();
}

class _ImportSongSheetState extends ConsumerState<ImportSongSheet> {
  static const _draftPath = '${userAudioPrefix}draft';

  final _name = TextEditingController();
  Uint8List? _bytes;
  Duration _length = Duration.zero;
  Duration _start = Duration.zero;
  bool _unreadable = false;
  bool _blocked = false;
  bool _playing = false;
  int _playRequest = 0;
  late final SoundPlayer _player = ref.read(soundPlayerProvider);

  @override
  void dispose() {
    // Only what this sheet plays: it may close without having read the player.
    if (_playing) unawaited(_player.stop());
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final picked = await ref.read(songPickerProvider)();
    if (picked == null || !mounted) return;
    await _stop();
    final length = await _player.addAudio(_draftPath, picked.bytes);
    if (!mounted) return;
    setState(() {
      _unreadable = length == null || length <= Duration.zero;
      if (_unreadable) return;
      _bytes = picked.bytes;
      _length = length!;
      _start = Duration.zero;
      _blocked = false;
      _name.text = _titleOf(picked.name);
    });
  }

  /// The file name without its extension.
  static String _titleOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot > 0 ? fileName.substring(0, dot) : fileName;
  }

  ClipWindow get _window => ClipWindow.of(_sound(id: 'draft'));

  Sound _sound({required String id}) => Sound(
    id: id,
    title: _name.text.trim(),
    source: SoundSource.user,
    genre: mySongsGenre,
    intensity: 2,
    duration: _length,
    clipStart: _start,
  );

  Future<void> _stop() async {
    _playRequest++;
    if (_playing) setState(() => _playing = false);
    await _player.stop();
  }

  Future<void> _preview() async {
    if (_playing) {
      await _stop();
      return;
    }
    final request = ++_playRequest;
    final window = _window;
    setState(() {
      _playing = true;
      _blocked = false;
    });
    try {
      await _player.unlock();
      await _player.play(
        _draftPath,
        from: window.start,
        to: window.end,
        volume: 1,
      );
    } on SoundBlockedException {
      if (mounted && request == _playRequest) setState(() => _blocked = true);
    } on Object {
      if (mounted && request == _playRequest) {
        setState(() => _unreadable = true);
      }
    }
    if (mounted && request == _playRequest) setState(() => _playing = false);
  }

  Future<void> _save() async {
    final bytes = _bytes;
    if (bytes == null || _name.text.trim().isEmpty) return;
    await _stop();
    final id = newId();
    await ref
        .read(userSongRepositoryProvider)
        .add(StoredSound(_sound(id: id), audioPath: userAudioPath(id)), bytes);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxStart = ClipWindow.latestStart(_length);
    final hasFile = _bytes != null;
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
            Text(tr.addSong, style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.s8),
            Text(tr.songFileHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: Space.s16),
            WideButton.secondary(
              label: tr.chooseSongFile,
              icon: Icons.audio_file_outlined,
              onPressed: _choose,
            ),
            if (_unreadable) ...[
              const SizedBox(height: Space.s8),
              Text(
                tr.songCannotRead,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (hasFile) ...[
              const SizedBox(height: Space.s16),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: tr.songName),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: Space.s16),
              Text(
                tr.songStartsAt(clipStartText(_start)),
                style: theme.textTheme.titleSmall,
              ),
              Slider(
                value: _start.inSeconds.toDouble().clamp(
                  0,
                  maxStart.inSeconds.toDouble(),
                ),
                max: maxStart.inSeconds.toDouble() < 1
                    ? 1
                    : maxStart.inSeconds.toDouble(),
                divisions: maxStart.inSeconds < 1 ? null : maxStart.inSeconds,
                label: clipStartText(_start),
                onChanged: maxStart == Duration.zero
                    ? null
                    : (value) {
                        if (_playing) unawaited(_stop());
                        setState(
                          () => _start = Duration(seconds: value.round()),
                        );
                      },
              ),
              Text(
                tr.songPartLength(
                  (_window.length.inMilliseconds / 1000).round().toString(),
                ),
                style: theme.textTheme.bodySmall,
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
                      onPressed: _preview,
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: WideButton(
                      label: tr.saveSong,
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
