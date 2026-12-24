import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/record.dart';
import 'package:shuffle_alarm/design/components/time_text.dart';
import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The alarm that rings next, as the cover of a record, which looks out at
/// the right: "Next alarm", its [time] in very big numerals, its [details]
/// and how long until it rings. Without a [time], [title] says that no alarm
/// is set.
class NextAlarmCard extends StatelessWidget {
  const NextAlarmCard({
    this.time,
    this.countdown,
    this.details,
    this.title,
    this.note,
    this.onTap,
    this.semanticsLabel,
    this.tagLabel = 'Next alarm',
    super.key,
  });

  /// The caption above the time.
  final String tagLabel;

  /// When the next alarm rings, or null if no alarm is on.
  final TimeOfDay? time;

  /// How long until it rings, such as "in 7 h 20 min".
  final String? countdown;

  /// Under the time, such as the alarm's label and days.
  final String? details;

  /// In the place of the time, such as "No alarm set".
  final String? title;

  /// Under the [title], such as "Tap New alarm to set one."
  final String? note;

  /// What a tap on the card does, such as opening tonight's mix.
  final VoidCallback? onTap;

  /// What screen readers say for the card, such as "Next alarm 7:00 AM, in
  /// 7 h 20 min".
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final wide = Layout.isWide(context);
    // Large text gets more of the card, and the record less.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final card = Material(
      color: c.coverStart,
      borderRadius: const BorderRadius.all(Radius.circular(Corners.cover)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final size = wide ? 486.0 : 214.0;
            // Where the record begins. On a phone its middle is near the
            // edge of the card; on a wide screen all of it is on the card
            // when that leaves the text its share.
            final left = wide
                ? math.max(
                    width * (large ? 0.66 : 0.54),
                    width - size - Space.s20,
                  )
                : width - size / 2 - (large ? -Space.s24 : Space.s20);
            final edge = wide ? Space.s48 : Space.s16;
            return Stack(
              children: [
                Positioned.fill(
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [c.coverStart, c.coverEnd, c.coverGlow],
                        stops: const [0, 0.6, 1],
                      ),
                    ),
                  ),
                ),
                // The light around the record.
                Positioned(
                  left: left - size * 0.25,
                  top: 0,
                  bottom: 0,
                  width: size * 1.5,
                  child: OverflowBox(
                    maxHeight: size * 1.5,
                    minHeight: size * 1.5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            c.coverGlow.withValues(alpha: 0.5),
                            c.coverGlow.withValues(alpha: 0.5),
                            c.coverGlow.withValues(alpha: 0),
                          ],
                          stops: const [0, 0.64, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: size,
                  child: OverflowBox(
                    maxHeight: size,
                    minHeight: size,
                    child: Record(size: size),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: wide ? 304 : 168,
                    maxWidth: left - (wide ? Space.s16 : Space.s8),
                    minWidth: left - (wide ? Space.s16 : Space.s8),
                  ),
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      edge,
                      wide ? Space.s32 : Space.s16,
                      0,
                      wide ? Space.s32 : Space.s16,
                    ),
                    child: _Texts(
                      tagLabel: tagLabel,
                      time: time,
                      countdown: countdown,
                      details: details,
                      title: title,
                      note: note,
                      wide: wide,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    return Semantics(
      container: true,
      label: semanticsLabel,
      button: onTap != null,
      image: onTap == null && time == null,
      onTap: onTap,
      child: semanticsLabel == null ? card : ExcludeSemantics(child: card),
    );
  }
}

class _Texts extends StatelessWidget {
  const _Texts({
    required this.tagLabel,
    required this.time,
    required this.countdown,
    required this.details,
    required this.title,
    required this.note,
    required this.wide,
  });

  final String tagLabel;
  final TimeOfDay? time;
  final String? countdown;
  final String? details;
  final String? title;
  final String? note;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final time = this.time;
    // All of it in the color of the text: the muted one is too faint on the
    // bright side of the light cover.
    final body = theme.bodyLarge!.copyWith(fontSize: wide ? 21 : null);
    final strong = WakemixFonts.weighted(body, FontWeight.w600);
    if (time == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Text(
              title!,
              style: wide ? theme.headlineLarge : theme.headlineMedium,
            ),
          if (note != null) ...[
            const SizedBox(height: Space.s8),
            Text(note!, style: body),
          ],
        ],
      );
    }
    // On one line, smaller when it is too long for it.
    Widget line(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        line(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (wide) ...[
                const Icon(Icons.alarm, size: 26),
                const SizedBox(width: Space.s12),
              ],
              Text(
                tagLabel,
                style: wide ? theme.titleLarge : theme.titleMedium,
              ),
            ],
          ),
        ),
        SizedBox(height: wide ? Space.s4 : 0),
        line(
          TimeText(
            time,
            style: theme.displayLarge!.copyWith(
              fontSize: wide ? TypeScale.heroWide : TypeScale.hero,
            ),
          ),
        ),
        SizedBox(height: wide ? Space.s4 : 0),
        if (wide)
          Wrap(
            spacing: Space.s12,
            children: [
              if (details != null) Text(details!, style: strong),
              if (details != null && countdown != null)
                Text('·', style: strong),
              if (countdown != null) Text(countdown!, style: strong),
            ],
          )
        else ...[
          if (details != null) Text(details!, style: strong),
          if (countdown != null) Text(countdown!, style: body),
        ],
      ],
    );
  }
}
