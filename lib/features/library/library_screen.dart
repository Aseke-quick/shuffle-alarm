import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/core/clip_rule.dart';
import 'package:shuffle_alarm/core/genres.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/section_label.dart';
import 'package:shuffle_alarm/design/components/status_view.dart';
import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/features/alarms/mix_preview.dart';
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
    final byGenre = <String, List<StoredSound>>{
      for (final stored in sounds)
        if (stored.sound.source == SoundSource.builtin) stored.sound.genre: [],
    };
    for (final stored in sounds) {
      if (stored.sound.source == SoundSource.builtin) {
        byGenre[stored.sound.genre]!.add(stored);
      }
    }
    final genres = sortGenres(byGenre.keys);
    return TabPage(
      title: Text(tr.tabLibrary),
      actions: const [SettingsButton()],
      body: songs.isEmpty && voices.isEmpty && genres.isEmpty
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
                  // An icon: the words are long in Russian at large text.
                  action: IconButton(
                    tooltip: tr.addVoice,
                    onPressed: () => showRecordVoiceSheet(context),
                    icon: const Icon(Icons.mic),
                  ),
                ),
                for (final voice in voices) _SongTile(song: voice),
                if (genres.isNotEmpty) SectionLabel(tr.soundLibrary),
                for (final genre in genres)
                  _GenreTile(genre: genre, clips: byGenre[genre]!),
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

/// A genre of the built-in library: opens to its clips, each with a preview.
class _GenreTile extends StatelessWidget {
  const _GenreTile({required this.genre, required this.clips});

  final String genre;
  final List<StoredSound> clips;

  @override
  Widget build(BuildContext context) {
    final sorted = [...clips]
      ..sort((a, b) => a.sound.intensity.compareTo(b.sound.intensity));
    return ExpansionTile(
      leading: const Icon(Icons.queue_music_outlined),
      title: Text(genreName(genre)),
      subtitle: Text(tr.soundCount(clips.length)),
      children: [for (final clip in sorted) _ClipTile(clip: clip)],
    );
  }
}

class _ClipTile extends ConsumerWidget {
  const _ClipTile({required this.clip});

  final StoredSound clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = clip.sound;
    final preview = ref.watch(mixPreviewProvider);
    final mine = preview?.soundId == sound.id;
    final title = soundTitle(sound);
    return ListTile(
      title: Text(title),
      subtitle: Text(strengthName(sound.intensity)),
      trailing: IconButton(
        tooltip: mine ? tr.stopPreview : tr.previewSound(title),
        icon: mine && preview!.loading
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(mine ? Icons.stop : Icons.play_arrow),
        onPressed: () async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          final outcome = await ref
              .read(mixPreviewProvider.notifier)
              .toggle(sound, audioPath: clip.audioPath, volume: 1);
          final message = previewProblem(outcome);
          if (message != null) {
            messenger?.showSnackBar(SnackBar(content: Text(message)));
          }
        },
      ),
    );
  }
}
