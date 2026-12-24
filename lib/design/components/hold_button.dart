import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/wide_button.dart';
import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// Stop when it is hard to stop: as big as the other Stop, but it works only
/// when it is held for [hold]. A fill grows while the finger stays (or Space
/// or Enter stays down), and lifting early drops it. A screen reader's long
/// press counts as a hold too. [hint] tells how to use it.
class HoldButton extends StatefulWidget {
  const HoldButton({
    required this.label,
    required this.hint,
    required this.onHeld,
    this.size = WideButtonSize.huge,
    this.hold = const Duration(seconds: 3),
    super.key,
  });

  final String label;

  /// Said under the label, such as "Hold for 3 seconds".
  final String hint;
  final VoidCallback? onHeld;
  final WideButtonSize size;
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
    final c = WakemixColors.of(context);
    final size = widget.size;
    final label = WakemixFonts.headingStyle(
      size: size.fontSize,
      height: 1.15,
      color: c.onAccent,
    );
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
          child: ClipRRect(
            borderRadius: BorderRadius.all(Radius.circular(size.radius)),
            child: ColoredBox(
              color: c.accent,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _fill,
                      builder: (context, _) => FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: _fill.value,
                        // Toward the color of the page's text: the words on
                        // the button read better on it, not worse.
                        child: ColoredBox(
                          color: Color.lerp(c.accent, c.text, 0.3)!,
                        ),
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: size.height),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s16,
                        vertical: Space.s12,
                      ),
                      child: Center(
                        heightFactor: 1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  IconTheme(
                                    data: IconThemeData(color: c.onAccent),
                                    child: const StopSquare(),
                                  ),
                                  const SizedBox(width: Space.s16),
                                  Text(widget.label, style: label),
                                ],
                              ),
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              widget.hint,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.labelMedium!
                                  .copyWith(color: c.onAccent),
                            ),
                          ],
                        ),
                      ),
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
