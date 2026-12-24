import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// A panel of a page: a rounded rectangle with a hairline around it, or
/// without one when it has a [fill] of its own, such as `WakemixColors.tint`.
///
/// With [onTap] the whole panel is a button, and [semanticsLabel] says what
/// it does.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(Space.s16),
    this.fill,
    this.onTap,
    this.semanticsLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// The color of the panel, instead of the plain surface with a hairline.
  final Color? fill;

  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final content = Padding(padding: padding, child: child);
    final panel = Material(
      color: fill ?? c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(Corners.panel)),
        side: fill == null ? BorderSide(color: c.outline) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    if (onTap == null || semanticsLabel == null) return panel;
    return Semantics(
      container: true,
      button: true,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: panel,
    );
  }
}
