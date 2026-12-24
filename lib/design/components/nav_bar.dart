import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// One tab of the app, in the [WakemixNavBar] or the [WakemixSidePanel].
@immutable
class NavDestination {
  const NavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// The tabs across the bottom of a phone, each an icon over a label. The open
/// one is in the accent color, with a bar on the line above it.
class WakemixNavBar extends StatelessWidget {
  const WakemixNavBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.outline)),
      ),
      child: SafeArea(
        top: false,
        child: ContentWidth(
          child: Row(
            children: [
              for (final (index, destination) in destinations.indexed)
                Expanded(
                  child: _BarItem(
                    destination: destination,
                    selected: index == selectedIndex,
                    onPressed: () => onSelected(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.destination,
    required this.selected,
    required this.onPressed,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final color = selected ? c.accentText : c.textMuted;
    final style = Theme.of(context).textTheme.labelMedium!;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: destination.label,
      onTap: onPressed,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Room for the bar on every tab, so the labels line up.
            AnimatedContainer(
              duration: Motion.of(context, Motion.fast),
              curve: Motion.curve,
              width: 60,
              height: 3.5,
              decoration: BoxDecoration(
                color: selected ? c.accent : c.accent.withValues(alpha: 0),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: Space.s8),
            Icon(
              selected ? destination.selectedIcon : destination.icon,
              color: color,
            ),
            const SizedBox(height: Space.s4),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s4,
                0,
                Space.s4,
                Space.s12,
              ),
              // A long word gets smaller rather than broken in two.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  destination.label,
                  style: selected
                      ? WakemixFonts.weighted(
                          style,
                          FontWeight.w700,
                        ).copyWith(color: color)
                      : style.copyWith(color: color),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The panel at the left of a wide screen: [header], such as the wordmark,
/// the tabs below each other, and at the bottom the [footer], such as
/// Settings. It scrolls when the window is low.
class WakemixSidePanel extends StatelessWidget {
  const WakemixSidePanel({
    required this.header,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.footer,
    required this.onFooter,
    super.key,
  });

  final Widget header;
  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// The row at the bottom, below a line. It opens a page of its own, so it
  /// is never the open tab.
  final NavDestination footer;
  final VoidCallback onFooter;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    // Large text gets a wider panel.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.5);
    return Container(
      width: Layout.sidePanelWidth * scale,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.outline)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          right: false,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Space.s32,
                            Space.s32 + Space.s8,
                            Space.s16,
                            Space.s48 + Space.s8,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: header,
                            ),
                          ),
                        ),
                        for (final (index, destination) in destinations.indexed)
                          _PanelItem(
                            destination: destination,
                            selected: index == selectedIndex,
                            onPressed: () => onSelected(index),
                          ),
                      ],
                    ),
                    Column(
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(
                            Space.s24,
                            Space.s24,
                            Space.s24,
                            Space.s20,
                          ),
                          child: Divider(),
                        ),
                        _PanelItem(
                          destination: footer,
                          quiet: true,
                          onPressed: onFooter,
                        ),
                        const SizedBox(height: Space.s20),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelItem extends StatelessWidget {
  const _PanelItem({
    required this.destination,
    required this.onPressed,
    this.selected,
    this.quiet = false,
  });

  final NavDestination destination;

  /// Whether it is the open tab, or null for a row that is no tab.
  final bool? selected;

  /// Whether it is less important than the tabs.
  final bool quiet;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = WakemixColors.of(context);
    final open = selected ?? false;
    final color = open
        ? c.accentText
        : quiet
        ? c.textMuted
        : c.text;
    const radius = BorderRadius.all(Radius.circular(Corners.key));
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s8,
      ),
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        label: destination.label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Material(
          color: open ? c.tint : c.tint.withValues(alpha: 0),
          borderRadius: radius,
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s16),
                child: Row(
                  children: [
                    Icon(
                      open ? destination.selectedIcon : destination.icon,
                      color: color,
                    ),
                    const SizedBox(width: Space.s16),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            destination.label,
                            style: Theme.of(context).textTheme.titleMedium!
                                .copyWith(color: color),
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
      ),
    );
  }
}
