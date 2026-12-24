import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/panel.dart';
import 'package:shuffle_alarm/design/components/record.dart';
import 'package:shuffle_alarm/design/components/time_text.dart';
import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// One alarm in the list: a small record, its [time], [details] such as its
/// label and days, its [status] such as "Rings in 7 h 20 min" or "Off", and
/// its switch. A tap on the row opens it.
///
/// While alarms are chosen from the list ([selected] is not null), a check mark
/// takes the place of the switch, and a tap on the row chooses it.
class AlarmTrackRow extends StatelessWidget {
  const AlarmTrackRow({
    required this.time,
    required this.details,
    required this.status,
    required this.enabled,
    required this.switchLabel,
    required this.onTap,
    required this.onEnabledChanged,
    this.tone = 1,
    this.selected,
    this.onLongPress,
    super.key,
  });

  final TimeOfDay time;
  final String details;
  final String status;

  /// Whether the alarm is on. An alarm that is off shows its time in grey,
  /// and its [status] says "Off".
  final bool enabled;

  /// The color of the small record, from 1 to 3 ([RecordTile.tone]).
  final int tone;

  /// What screen readers call the switch, such as "7:00 AM alarm".
  final String switchLabel;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Whether the alarm is chosen; null when none can be.
  final bool? selected;
  final ValueChanged<bool> onEnabledChanged;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Layout.gutter,
        0,
        Layout.gutter,
        Space.s8 + 2,
      ),
      child: Panel(
        padding: EdgeInsets.zero,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The record is decoration: it gives way when the text needs the
            // room, such as with large text on a small phone.
            final roomForTile = 300 + (textScale - 1) * 240;
            // On a wide row the details stand beside the time.
            final beside = constraints.maxWidth >= 460 * textScale;
            final timeText = TimeText(
              time,
              style: theme.headlineSmall!,
              color: enabled ? c.text : c.textDisabled,
            );
            final detailsText = Text(
              details,
              style: beside
                  ? theme.titleMedium!.copyWith(
                      color: enabled ? null : c.textMuted,
                    )
                  : WakemixFonts.weighted(
                      theme.bodySmall!,
                      FontWeight.w600,
                    ).copyWith(color: enabled ? null : c.textMuted),
            );
            final statusText = Text(
              status,
              style: theme.bodySmall!.copyWith(color: c.textMuted),
            );
            return Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onTap,
                    onLongPress: onLongPress,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: beside ? 92 : 78),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Space.s12,
                          Space.s8 + 2,
                          Space.s8,
                          Space.s8 + 2,
                        ),
                        child: Row(
                          children: [
                            if (constraints.maxWidth >= roomForTile) ...[
                              RecordTile(tone: tone, active: enabled),
                              SizedBox(width: beside ? Space.s20 : Space.s12),
                            ] else
                              const SizedBox(width: Space.s4),
                            if (beside) ...[
                              // One width for every time, so the details of
                              // the rows line up.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: 142 * textScale,
                                ),
                                child: timeText,
                              ),
                              const SizedBox(width: Space.s8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    detailsText,
                                    const SizedBox(height: Space.s4),
                                    statusText,
                                  ],
                                ),
                              ),
                            ] else
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: Space.s8,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.end,
                                      children: [
                                        timeText,
                                        // Down to the line the time is on.
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 3,
                                          ),
                                          child: detailsText,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    statusText,
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: Space.s12),
                  child: Semantics(
                    label: switchLabel,
                    child: selected == null
                        ? Switch(value: enabled, onChanged: onEnabledChanged)
                        : Checkbox(
                            value: selected,
                            shape: const CircleBorder(),
                            onChanged: (_) => onTap(),
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
