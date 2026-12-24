import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/core/clip_rule.dart';
import 'package:shuffle_alarm/core/genres.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/design/components/genre_cover.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/panel.dart';
import 'package:shuffle_alarm/design/components/section_label.dart';
import 'package:shuffle_alarm/design/components/sound_row.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';
import 'package:shuffle_alarm/features/alarms/mix_preview.dart';
import 'package:shuffle_alarm/features/library/import_song_sheet.dart';
import 'package:shuffle_alarm/features/library/record_voice_sheet.dart';
import 'package:shuffle_alarm/features/settings/settings_button.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// The Library tab: the user's songs (task 2.6), their voice messages, and
/// the sound library by genre (task 3.7).
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  static const path = '/library';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sounds = ref.watch(storedSoundsProvider).value ?? const [];
    List<StoredSound> of(SoundSource source) => [
      for (final stored in sounds)
        if (stored.sound.source == source) stored,
    ];
    final byGenre = <String, List<StoredSound>>{};
    for (final stored in of(SoundSource.builtin)) {
      byGenre.putIfAbsent(stored.sound.genre, () => []).add(stored);
    }
    final genres = sortGenres(byGenre.keys);
    final mine = [
      const SizedBox(height: Space.s4),
      _MySounds(
        title: tr.mySongs,
        emptyText: tr.mySongsEmpty,
        tinted: true,
        sounds: of(SoundSource.user),
        action: FilledButton.icon(
          onPressed: () => unawaited(showImportSongSheet(context)),
          icon: const Icon(Icons.add, size: 20),
          label: Text(tr.addSong),
        ),
      ),
      _MySounds(
        title: tr.myVoices,
        emptyText: tr.myVoicesEmpty,
        sounds: of(SoundSource.voice),
        // An icon: the words are long in Russian at large text.
        action: RoundButton(
          icon: Icons.mic_none,
          tooltip: tr.addVoice,
          onPressed: () => unawaited(showRecordVoiceSheet(context)),
        ),
      ),
    ];
    final library = [
      if (genres.isNotEmpty) SectionLabel(tr.soundLibrary),
      for (final genre in genres)
        _GenrePanel(key: ValueKey(genre), genre: genre, clips: byGenre[genre]!),
    ];
    return TabPage(
      title: Text(tr.tabLibrary),
      wideTitle: Text(tr.tabLibrary),
      actions: const [SettingsButton()],
      body: Layout.isWide(context)
          ? WideColumns(left: mine, right: library)
          : ContentWidth(
              child: ListView(
                padding: const EdgeInsets.only(bottom: Space.s24),
                children: [...mine, ...library],
              ),
            ),
    );
  }
}

/// The margins of a panel of this page.
const _panelMargin = EdgeInsets.fromLTRB(
  Layout.gutter,
  0,
  Layout.gutter,
  Space.s8 + 2,
);

/// The songs or the voice messages of the user, with a button to add one.
class _MySounds extends StatelessWidget {
  const _MySounds({
    required this.title,
    required this.emptyText,
    required this.sounds,
    required this.action,
    this.tinted = false,
  });

  final String title;

  /// Said while there are none.
  final String emptyText;
  final List<StoredSound> sounds;
  final Widget action;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final titleText = Semantics(
      header: true,
      child: Text(title, style: theme.titleMedium),
    );
    return Padding(
      padding: _panelMargin,
      child: Panel(
        fill: tinted ? c.tint : null,
        padding: const EdgeInsets.fromLTRB(
          Space.s16,
          Space.s12,
          Space.s12,
          Space.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Large text needs the whole width for each.
            if (large) ...[
              titleText,
              const SizedBox(height: Space.s8),
              action,
            ] else
              Row(
                children: [
                  Expanded(child: titleText),
                  const SizedBox(width: Space.s8),
                  action,
                ],
              ),
            if (sounds.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Space.s8, right: Space.s4),
                child: Text(
                  emptyText,
                  style: theme.bodySmall!.copyWith(color: c.textMuted),
                ),
              ),
            for (final stored in sounds) _MySoundRow(stored: stored),
          ],
        ),
      ),
    );
  }
}

class _MySoundRow extends ConsumerWidget {
  const _MySoundRow({required this.stored});

  final StoredSound stored;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = WakemixColors.of(context);
    final sound = stored.sound;
    final window = ClipWindow.of(sound);
    final isVoice = sound.source == SoundSource.voice;
    final seconds = (window.length.inMilliseconds / 1000).round().toString();
    return SoundRow(
      leading: Icon(
        isVoice ? Icons.mic_none : Icons.music_note,
        size: 22,
        color: c.accentText,
      ),
      title: sound.title,
      details: isVoice
          ? tr.voiceClip(seconds)
          : tr.songClip(seconds, clipStartText(window.start)),
      trailing: IconButton(
        tooltip: tr.deleteSongLabel(sound.title),
        icon: const Icon(Icons.delete_outline),
        color: c.textMuted,
        onPressed: () => ref.read(userSongRepositoryProvider).remove(sound.id),
      ),
    );
  }
}

/// The cover that stands for [genre].
CoverArt _coverOf(String genre) => switch (genre) {
  'electronic' || 'hip-hop' || 'pop' => CoverArt.waves,
  'acoustic' || 'classical' || 'rock' => CoverArt.strings,
  'nature' => CoverArt.sunrise,
  _ => CoverArt.record,
};

/// A genre of the sound library: a tap opens it to its clips, each with a
/// preview.
class _GenrePanel extends StatefulWidget {
  const _GenrePanel({required this.genre, required this.clips, super.key});

  final String genre;
  final List<StoredSound> clips;

  @override
  State<_GenrePanel> createState() => _GenrePanelState();
}

class _GenrePanelState extends State<_GenrePanel> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    final sorted = [...widget.clips]
      ..sort((a, b) => a.sound.intensity.compareTo(b.sound.intensity));
    final color = _open ? c.accentText : null;
    return Padding(
      padding: _panelMargin,
      child: Panel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            MergeSemantics(
              child: Semantics(
                button: true,
                expanded: _open,
                child: InkWell(
                  onTap: () => setState(() => _open = !_open),
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s12),
                    child: Row(
                      children: [
                        GenreCover(_coverOf(widget.genre)),
                        const SizedBox(width: Space.s12 + 2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                genreName(widget.genre),
                                style: theme.titleLarge!.copyWith(
                                  fontSize: 19,
                                  color: color,
                                ),
                              ),
                              Text(
                                tr.soundCount(widget.clips.length),
                                style: theme.bodySmall!.copyWith(
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          _open ? Icons.expand_less : Icons.expand_more,
                          color: color ?? c.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: Motion.of(context, Motion.medium),
              curve: Motion.curve,
              alignment: Alignment.topCenter,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.s16,
                        0,
                        Space.s12,
                        Space.s8,
                      ),
                      child: Column(
                        children: [
                          const Divider(),
                          const SizedBox(height: Space.s4),
                          for (final clip in sorted) _ClipRow(clip: clip),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClipRow extends ConsumerWidget {
  const _ClipRow({required this.clip});

  final StoredSound clip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = clip.sound;
    final preview = ref.watch(mixPreviewProvider);
    final mine = preview?.soundId == sound.id;
    final title = soundTitle(sound);
    return SoundRow(
      leading: StrengthBars(sound.intensity),
      title: title,
      details: strengthName(sound.intensity),
      trailing: RoundButton(
        tooltip: mine ? tr.stopPreview : tr.previewSound(title),
        icon: mine ? Icons.stop : Icons.play_arrow,
        loading: mine && preview!.loading,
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
