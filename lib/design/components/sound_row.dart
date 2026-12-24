import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// One sound in a panel of the Library: a small [leading] sign, such as the
/// [StrengthBars], its [title] over its [details], and a button at the end.
class SoundRow extends StatelessWidget {
  const SoundRow({
    required this.leading,
    required this.title,
    required this.details,
    required this.trailing,
    super.key,
  });

  final Widget leading;
  final String title;
  final String details;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s4),
      child: Row(
        children: [
          SizedBox(width: 24, child: Center(child: leading)),
          const SizedBox(width: Space.s12),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: WakemixFonts.weighted(
                      theme.bodyMedium!,
                      FontWeight.w500,
                    ),
                  ),
                  Text(
                    details,
                    style: theme.bodySmall!.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: Space.s8),
          trailing,
        ],
      ),
    );
  }
}

/// How strong a sound is, as three small bars, of which [intensity] (from 1
/// to 3) are filled in the color of that strength. Decoration: the row says
/// it in words.
class StrengthBars extends StatelessWidget {
  const StrengthBars(this.intensity, {super.key});

  final int intensity;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (index, height) in const [10.0, 15.0, 20.0].indexed)
            Container(
              width: 4,
              height: height,
              margin: EdgeInsets.only(left: index == 0 ? 0 : 2.5),
              decoration: BoxDecoration(
                color: index < intensity ? c.strength(intensity) : c.outline,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small round button on the tint, such as Play next to a sound. While
/// [loading], a circle turns in it.
class RoundButton extends StatelessWidget {
  const RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      // 40 dp to the eye, 48 dp to the finger.
      style: IconButton.styleFrom(
        backgroundColor: c.tint,
        foregroundColor: c.accentText,
        minimumSize: const Size.square(40),
        fixedSize: const Size.square(40),
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: loading
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: c.accentText,
                // A still arc when the platform asks for less motion.
                value: Motion.reduceMotion(context) ? 0.25 : null,
              ),
            )
          : Icon(icon),
    );
  }
}
