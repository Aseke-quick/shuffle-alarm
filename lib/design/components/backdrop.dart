import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// The page behind everything: its plain color, and with [glow] a soft light
/// a little above its middle, where the record of the ringing page is.
class Backdrop extends StatelessWidget {
  const Backdrop({required this.child, this.glow = false, super.key});

  final Widget child;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: c.background),
      child: !glow
          ? child
          : DecoratedBox(
              // One gradient, so it costs no blur.
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.2),
                  radius: 0.62,
                  colors: [
                    c.glow,
                    c.glow,
                    c.glow.withValues(alpha: c.glow.a * 0.35),
                    c.glow.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.3, 0.62, 1],
                ),
              ),
              child: child,
            ),
    );
  }
}
