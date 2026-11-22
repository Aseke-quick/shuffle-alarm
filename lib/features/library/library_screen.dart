import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/core/clip_rule.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/section_label.dart';
import 'package:shuffle_alarm/design/components/status_view.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/features/library/import_song_sheet.dart';
import 'package:shuffle_alarm/features/library/record_voice_sheet.dart';
import 'package:shuffle_alarm/features/settings/settings_button.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// The Library tab: the songs the user imported (task 2.6). The sound
/// library of task 3.7 joins them here.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  static const path = '/library';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sounds = ref.watch(storedSoundsProvider).value ?? const [];
    final songs = [
      for (final stored in sounds)
        if (stored.sound.source == SoundSource.user) stored,
    ];
    final voices = [
      for (final stored in sounds)
        if (stored.sound.source == SoundSource.voice) stored,
    ];
    return TabPage(
      title: Text(tr.tabLibrary),
      actions: const [SettingsButton()],
      body: songs.isEmpty && voices.isEmpty
          ? StatusView(
              icon: Icons.library_music_outlined,
              title: tr.mySongs,
              message: '${tr.mySongsEmpty}\n${tr.myVoicesEmpty}',
              action: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WideButton(
                    label: tr.addSong,
                    onPressed: () => showImportSongSheet(context),
                  ),
                  const SizedBox(height: Space.s8),
                  WideButton.secondary(
                    label: tr.addVoice,
                    icon: Icons.mic,
                    onPressed: () => showRecordVoiceSheet(context),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: Space.s24),
              children: [
                SectionLabel(
                  tr.mySongs,
                  action: TextButton.icon(
                    onPressed: () => showImportSongSheet(context),
                    icon: const Icon(Icons.add),
                    label: Text(tr.addSong),
                  ),
                ),
                for (final song in songs) _SongTile(song: song),
                SectionLabel(
                  tr.myVoices,
                  action: TextButton.icon(
                    onPressed: () => showRecordVoiceSheet(context),
                    icon: const Icon(Icons.mic),
                    label: Text(tr.addVoice),
                  ),
                ),
                for (final voice in voices) _SongTile(song: voice),
              ],
            ),
    );
  }
}

class _SongTile extends ConsumerWidget {
  const _SongTile({required this.song});

  final StoredSound song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = song.sound;
    final window = ClipWindow.of(sound);
    final isVoice = sound.source == SoundSource.voice;
    return ListTile(
      leading: Icon(isVoice ? Icons.mic : Icons.music_note),
      title: Text(sound.title),
      subtitle: Text(
        isVoice
            ? tr.voiceClip(
                (window.length.inMilliseconds / 1000).round().toString(),
              )
            : tr.songClip(
                (window.length.inMilliseconds / 1000).round().toString(),
                clipStartText(window.start),
              ),
      ),
      trailing: IconButton(
        tooltip: tr.deleteSongLabel(sound.title),
        icon: const Icon(Icons.delete_outline),
        onPressed: () => ref.read(userSongRepositoryProvider).remove(sound.id),
      ),
    );
  }
}
