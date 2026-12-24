import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/panel.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// A panel with one fact: a [label] and an [icon] at the top, then [child] or
/// a [text]. Without a [text], the label itself says it, so it is bold. With
/// [onTap] the whole tile is a button.
class InfoTile extends StatelessWidget {
  const InfoTile({
    required this.label,
    required this.icon,
    this.text,
    this.child,
    this.tinted = false,
    this.onTap,
    this.semanticsLabel,
    super.key,
  });

  final String label;
  final IconData icon;

  /// What the tile says, such as "Bed by 10:30 PM for 8 h of sleep".
  final String? text;

  /// Under the label, above the [text], such as the bars of a mix.
  final Widget? child;

  /// Whether the panel is filled with the tint, to stand out.
  final bool tinted;

  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    return Panel(
      onTap: onTap,
      semanticsLabel: semanticsLabel,
      fill: tinted ? c.tint : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: text == null
                      ? theme.titleMedium
                      : theme.bodySmall!.copyWith(color: c.textMuted),
                ),
              ),
              const SizedBox(width: Space.s8),
              Icon(icon, size: 22, color: c.accentText),
            ],
          ),
          if (child != null) ...[const SizedBox(height: Space.s12), child!],
          if (text != null) ...[
            const SizedBox(height: Space.s4),
            Text(text!, style: theme.titleMedium),
          ],
        ],
      ),
    );
  }
}
