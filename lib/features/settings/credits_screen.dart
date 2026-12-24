import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shuffle_alarm/data/library_manifest.dart';
import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/panel.dart';
import 'package:shuffle_alarm/design/components/section_label.dart';
import 'package:shuffle_alarm/design/components/status_view.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// Reads the clips of the bundled library for the Credits screen. Tests
/// override it.
final libraryEntriesProvider = Provider<Future<List<LibraryEntry>> Function()>(
  (ref) =>
      () => loadLibraryManifest(rootBundle),
);

final FutureProvider<List<LibraryEntry>> _creditsProvider =
    FutureProvider.autoDispose((ref) => ref.watch(libraryEntriesProvider)());

/// The Credits screen (task 3.6): the attribution of every bundled clip, as
/// `manifest.json` gives it. CC BY needs it; our own clips are listed too.
class CreditsScreen extends ConsumerWidget {
  const CreditsScreen({super.key});

  static const path = '/credits';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(_creditsProvider);
    return PageScaffold(
      appBar: ContentAppBar(title: Text(tr.credits)),
      body: ContentWidth(
        child: switch (entries) {
          AsyncData(:final value) when value.isNotEmpty => _list(
            context,
            value,
          ),
          AsyncData() => StatusView(
            icon: Icons.favorite_border,
            title: tr.credits,
            message: tr.creditsEmpty,
          ),
          AsyncError() => StatusView(
            icon: Icons.error_outline,
            title: tr.credits,
            message: tr.creditsError,
            action: TextButton(
              onPressed: () => ref.invalidate(_creditsProvider),
              child: Text(tr.tryAgain),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _list(BuildContext context, List<LibraryEntry> entries) {
    final theme = Theme.of(context);
    final licensed = [
      for (final e in entries)
        if (e.license.toLowerCase() != 'original') e,
    ];
    final own = [
      for (final e in entries)
        if (e.license.toLowerCase() == 'original') e,
    ];
    Widget card(LibraryEntry e) => Padding(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        0,
        Layout.gutter,
        Space.s12,
      ),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.attribution, style: theme.textTheme.bodyMedium),
            const SizedBox(height: Space.s4),
            Text(
              '${e.license} · ${e.sourceUrl}',
              style: theme.textTheme.bodySmall!.copyWith(
                color: WakemixColors.of(context).textMuted,
              ),
            ),
          ],
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.only(bottom: Space.s24),
      children: [
        if (licensed.isNotEmpty) ...[
          SectionLabel(tr.creditsMusic),
          for (final e in licensed) card(e),
        ],
        if (own.isNotEmpty) ...[
          SectionLabel(tr.creditsOwn),
          for (final e in own) card(e),
        ],
      ],
    );
  }
}
