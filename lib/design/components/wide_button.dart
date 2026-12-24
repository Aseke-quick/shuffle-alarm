import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// How big a [WideButton] is. The two bigger ones are for the ringing page,
/// where they are hit half asleep.
enum WideButtonSize {
  normal(Layout.wideButtonHeight, TypeScale.card, Corners.panel),

  /// Snooze.
  large(70, 20, Corners.panel),

  /// Stop.
  huge(94, 31, Corners.cover);

  WideButtonSize(this.height, this.fontSize, this.radius);

  final double height;
  final double fontSize;
  final double radius;
}

/// A full-width button: the accent one for the main action of a screen, or
/// an outlined one ([WideButton.secondary]). A long label takes a second
/// line; the one word on a huge button gets smaller instead.
class WideButton extends StatelessWidget {
  const WideButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.size = WideButtonSize.normal,
    this.danger = false,
    super.key,
  }) : secondary = false;

  const WideButton.secondary({
    required this.label,
    required this.onPressed,
    this.icon,
    this.leading,
    this.size = WideButtonSize.normal,
    super.key,
  }) : secondary = true,
       danger = false;

  final String label;

  /// Null while the action is not possible, such as during a save.
  final VoidCallback? onPressed;
  final IconData? icon;

  /// In the place of the [icon], such as the [StopSquare].
  final Widget? leading;
  final bool secondary;

  /// Whether it deletes something.
  final bool danger;
  final WideButtonSize size;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final style = ButtonStyle(
      backgroundColor: danger && onPressed != null
          ? WidgetStatePropertyAll(c.danger)
          : null,
      minimumSize: WidgetStatePropertyAll(Size.fromHeight(size.height)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: size == WideButtonSize.huge ? Space.s16 : Space.s24,
          vertical: Space.s12,
        ),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(size.radius)),
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        WakemixFonts.headingStyle(size: size.fontSize, height: 1.15),
      ),
      foregroundColor: secondary && onPressed != null
          ? WidgetStatePropertyAll(c.text)
          : null,
    );
    final text = Text(label, textAlign: TextAlign.center);
    final iconWidget =
        leading ??
        (icon == null
            ? null
            : Icon(icon, size: size == WideButtonSize.normal ? 22 : 28));
    final child = size == WideButtonSize.huge
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (iconWidget != null) ...[
                  iconWidget,
                  const SizedBox(width: Space.s16),
                ],
                text,
              ],
            ),
          )
        : iconWidget == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              SizedBox(
                width: size == WideButtonSize.large ? Space.s16 : Space.s12,
              ),
              Flexible(child: text),
            ],
          );
    return secondary
        ? OutlinedButton(onPressed: onPressed, style: style, child: child)
        : FilledButton(onPressed: onPressed, style: style, child: child);
  }
}

/// The square of Stop, as on a tape recorder, in the color of the text of its
/// button.
class StopSquare extends StatelessWidget {
  const StopSquare({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 21,
    height: 21,
    decoration: BoxDecoration(
      color: IconTheme.of(context).color,
      borderRadius: const BorderRadius.all(Radius.circular(5)),
    ),
  );
}
