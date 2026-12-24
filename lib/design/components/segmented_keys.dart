import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/tokens.dart';

/// A row of keys of which one is chosen, such as AM and PM, or the period of
/// the Analytics tab: the chosen key is filled with the accent.
class SegmentedKeys<T> extends StatelessWidget {
  const SegmentedKeys({
    required this.keys,
    required this.selected,
    required this.onSelected,
    this.expand = false,
    super.key,
  });

  /// The values in order, each with its text.
  final Map<T, String> keys;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Whether the keys share the whole width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final items = [
      for (final MapEntry(key: value, value: label) in keys.entries)
        _Key(
          label: label,
          selected: value == selected,
          onPressed: () => onSelected(value),
        ),
    ];
    return Material(
      color: c.tint,
      borderRadius: const BorderRadius.all(Radius.circular(Corners.key)),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final item in items)
            if (expand) Expanded(child: item) else item,
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    const radius = BorderRadius.all(Radius.circular(Corners.inner));
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: radius,
        // The gap around the chosen key belongs to its touch target.
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            curve: Motion.curve,
            constraints: const BoxConstraints(
              minWidth: 60,
              minHeight: Layout.minTouchTarget - 6,
            ),
            padding: const EdgeInsets.symmetric(horizontal: Space.s8),
            decoration: BoxDecoration(
              color: selected ? c.accent : null,
              borderRadius: radius,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge!
                      .copyWith(color: selected ? c.onAccent : c.text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
