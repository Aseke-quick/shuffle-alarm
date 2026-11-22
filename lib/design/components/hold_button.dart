import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/wide_button.dart';

/// A button that does its action only when it is held for [hold]: a fill
/// grows while the finger stays (or Space or Enter stays down), and lifting
/// early drops it. A screen reader's long press counts as a hold too.
/// [hint] tells how to use it.
class HoldButton extends StatefulWidget {
  const HoldButton({
    required this.label,
    required this.hint,
    required this.onHeld,
    this.hold = const Duration(seconds: 3),
    super.key,
  });

  final String label;

  /// Said under the label, such as "Hold for 3 seconds".
  final String hint;
  final VoidCallback? onHeld;
  final Duration hold;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: widget.hold,
    // The hold is a safeguard, not motion: "reduce motion" must not shorten it.
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_done);

  void _done(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onHeld?.call();
  }

  void _down() {
    if (widget.onHeld != null && !_fill.isAnimating) _fill.forward();
  }

  void _up() {
    if (_fill.status != AnimationStatus.completed) {
      _fill.animateBack(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: widget.onHeld != null,
      label: '${widget.label}. ${widget.hint}',
      onLongPress: widget.onHeld,
      excludeSemantics: true,
      child: Focus(
        onKeyEvent: (node, event) {
          if (event.logicalKey != LogicalKeyboardKey.space &&
              event.logicalKey != LogicalKeyboardKey.enter) {
            return KeyEventResult.ignored;
          }
          if (event is KeyDownEvent) _down();
          if (event is KeyUpEvent) _up();
          return KeyEventResult.handled;
        },
        child: Listener(
          onPointerDown: (_) => _down(),
          onPointerUp: (_) => _up(),
          onPointerCancel: (_) => _up(),
          child: SizedBox(
            height: WideButton.tallHeight,
            child: ClipPath(
              clipper: const ShapeBorderClipper(shape: StadiumBorder()),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: scheme.primary.withValues(alpha: 0.55)),
                  AnimatedBuilder(
                    animation: _fill,
                    builder: (context, _) => FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _fill.value,
                      child: ColoredBox(color: scheme.primary),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                        Text(
                          widget.hint,
                          style: theme.textTheme.bodySmall!.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
