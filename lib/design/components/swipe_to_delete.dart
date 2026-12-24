import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// A row that moves left under the finger, and then shows a round bin at its
/// end, as the alarms of an iPhone do. A tap on the bin deletes; a tap
/// anywhere else closes the row again.
///
/// A screen reader gets the same as an action of the row, called [label].
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({
    required this.label,
    required this.onDelete,
    required this.child,
    super.key,
  });

  /// What the bin does, such as "Delete alarm".
  final String label;
  final VoidCallback onDelete;

  /// A row with the margins of a page, and the gap of `AlarmTrackRow` below it.
  final Widget child;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete>
    with SingleTickerProviderStateMixin {
  static const double _bin = 56;
  static const double _extent = _bin + Space.s12;

  /// From 0, closed, to 1, open.
  late final _open = AnimationController(vsync: this, duration: Motion.medium);

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _settle({required bool open}) {
    final target = open ? 1.0 : 0.0;
    if (Motion.reduceMotion(context)) {
      _open.value = target;
    } else {
      _open.animateTo(target, curve: Motion.curve);
    }
  }

  void _onDragEnd(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    _settle(open: speed.abs() > 300 ? speed < 0 : _open.value > 0.5);
  }

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.label): widget.onDelete,
      },
      child: TapRegion(
        onTapOutside: (_) {
          if (_open.value > 0) _settle(open: false);
        },
        child: GestureDetector(
          onHorizontalDragUpdate: (details) =>
              _open.value -= details.primaryDelta! / _extent,
          onHorizontalDragEnd: _onDragEnd,
          onHorizontalDragCancel: () => _settle(open: _open.value > 0.5),
          child: AnimatedBuilder(
            animation: _open,
            child: widget.child,
            builder: (context, child) => Stack(
              children: [
                if (_open.value > 0)
                  Positioned(
                    right: Layout.gutter,
                    top: 0,
                    bottom: Space.s8 + 2,
                    child: Center(
                      child: Opacity(
                        opacity: _open.value,
                        child: IconButton.filled(
                          tooltip: widget.label,
                          style: IconButton.styleFrom(
                            fixedSize: const Size.square(_bin),
                            backgroundColor: c.danger,
                            foregroundColor: c.onAccent,
                          ),
                          onPressed: widget.onDelete,
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(-_open.value * _extent, 0),
                  child: GestureDetector(
                    // An open row closes, and nothing on it is tapped.
                    onTap: _open.value > 0 ? () => _settle(open: false) : null,
                    child: AbsorbPointer(
                      absorbing: _open.value > 0,
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
