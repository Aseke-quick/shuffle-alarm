import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/backdrop.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// A page: a [Scaffold] over the [Backdrop].
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.glow = false,
    super.key,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? bottomNavigationBar;

  /// Whether a soft light shines on the page ([Backdrop.glow]).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Backdrop(
      glow: glow,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: appBar,
        body: body,
        bottomNavigationBar: bottomNavigationBar,
      ),
    );
  }
}

/// The page of a tab, inside the app's shell, which paints the backdrop and
/// holds the tabs. On a phone it has an app bar with [title] and [actions].
/// On a wide screen the shell's side panel has the name of the app and
/// Settings, so only a [wideTitle] is left for the page to show.
class TabPage extends StatelessWidget {
  const TabPage({
    required this.body,
    this.title,
    this.wideTitle,
    this.actions,
    super.key,
  });

  final Widget? title;

  /// The title of the page on a wide screen, or null for none.
  final Widget? wideTitle;
  final List<Widget>? actions;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final wide = Layout.isWide(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: !wide
          ? ContentAppBar(title: title, actions: actions, large: true)
          : wideTitle == null
          ? null
          : ContentAppBar(title: wideTitle, large: true, wide: true),
      body: body,
    );
  }
}

/// [child] at most [Layout.maxContentWidth] wide, centered: one column, as on
/// a phone. With [wide], at most [Layout.maxWideWidth], for a page that lays
/// out two columns on a laptop.
class ContentWidth extends StatelessWidget {
  const ContentWidth({required this.child, this.wide = false, super.key});

  final Widget child;

  /// Whether the content may take the width of a wide page.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      // As tall as the child, so it also fits where the height is open,
      // such as in a bottom bar.
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: wide ? Layout.maxWideWidth : Layout.maxContentWidth,
        ),
        child: child,
      ),
    );
  }
}

/// The two columns of a wide page, which scroll together: [left] and [right],
/// as wide as the numbers of [flex] say.
class WideColumns extends StatelessWidget {
  const WideColumns({
    required this.left,
    required this.right,
    this.flex = const (5, 6),
    super.key,
  });

  final List<Widget> left;
  final List<Widget> right;
  final (int, int) flex;

  @override
  Widget build(BuildContext context) {
    return ContentWidth(
      wide: true,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Layout.wideGutter - Layout.gutter,
          Space.s8,
          Layout.wideGutter - Layout.gutter,
          Space.s24,
        ),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (children, flex) in [
                (left, flex.$1),
                (right, flex.$2),
              ])
                Expanded(
                  flex: flex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// An [AppBar] as wide as the content below it ([ContentWidth]). A long
/// title gets smaller rather than cut off.
class ContentAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ContentAppBar({
    this.title,
    this.actions,
    this.wide = false,
    this.large = false,
    super.key,
  });

  final Widget? title;
  final List<Widget>? actions;

  /// Whether the page below it is a wide one ([ContentWidth.wide]).
  final bool wide;

  /// Whether it is the bar of a tab, with a bigger title.
  final bool large;

  /// The height of a bar, of a [large] one, and of a large one on a wide
  /// screen: its title is in line with the wordmark of the side panel.
  static const height = 64.0;
  static const largeHeight = 72.0;
  static const wideHeight = 104.0;

  double get _height => !large
      ? height
      : wide
      ? wideHeight
      : largeHeight;

  @override
  Size get preferredSize => Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) {
    return ContentWidth(
      wide: wide,
      child: AppBar(
        toolbarHeight: _height,
        // A tab on a wide screen: in line with its columns.
        titleSpacing: large && wide ? Layout.wideGutter : null,
        titleTextStyle: large
            ? Theme.of(context).textTheme.headlineLarge
            : null,
        title: title == null
            ? null
            : FittedBox(fit: BoxFit.scaleDown, child: title),
        actions: [
          ...?actions,
          const SizedBox(width: Space.s4),
        ],
      ),
    );
  }
}

/// The main action of a screen: [child], usually a `WideButton`, at the
/// bottom, where a thumb reaches it.
class BottomAction extends StatelessWidget {
  const BottomAction({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: Space.s16),
      // The margins are inside the width, as those of the content are.
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Layout.gutter,
            Space.s8,
            Layout.gutter,
            0,
          ),
          child: child,
        ),
      ),
    );
  }
}
