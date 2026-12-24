import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/layout.dart';
import 'package:shuffle_alarm/design/components/nav_bar.dart';
import 'package:shuffle_alarm/design/components/wordmark.dart';
import 'package:shuffle_alarm/design/tokens.dart';
import 'package:shuffle_alarm/features/alarms/alarm_editor_screen.dart';
import 'package:shuffle_alarm/features/alarms/alarms_screen.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix_screen.dart';
import 'package:shuffle_alarm/features/insights/analytics_screen.dart';
import 'package:shuffle_alarm/features/library/library_screen.dart';
import 'package:shuffle_alarm/features/ringing/morning_card.dart';
import 'package:shuffle_alarm/features/ringing/morning_card_screen.dart';
import 'package:shuffle_alarm/features/ringing/ringing_controller.dart';
import 'package:shuffle_alarm/features/ringing/ringing_screen.dart';
import 'package:shuffle_alarm/features/settings/alarm_permissions_screen.dart';
import 'package:shuffle_alarm/features/settings/bedtime_reminder_screen.dart';
import 'package:shuffle_alarm/features/settings/credits_screen.dart';
import 'package:shuffle_alarm/features/settings/settings_screen.dart';
import 'package:shuffle_alarm/l10n/texts.dart';

/// All pages of the app: three bottom tabs, and Settings above them.
///
/// Every `ProviderScope` builds its own router, so each widget test starts
/// fresh on the Alarms tab.
final routerProvider = Provider<GoRouter>((ref) {
  // The navigator of the whole app, above the tabs.
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    // A browser tells the app about its Back and Forward as a new address,
    // which no `PopScope` can stop. So while an alarm rings, every address
    // stays on the ringing screen: without it the sound would go on with no
    // Stop in sight. Without a ring, its address opens the Alarms tab, as the
    // address of the Morning card does without a card.
    redirect: (context, state) {
      final ringing = ref.read(ringingProvider) != null;
      final onRinging = state.matchedLocation == RingingScreen.path;
      if (ringing && !onRinging) return RingingScreen.path;
      if (!ringing && onRinging) return AlarmsScreen.path;
      if (state.matchedLocation == MorningCardScreen.path &&
          ref.read(morningCardProvider) == null) {
        return AlarmsScreen.path;
      }
      return null;
    },
    routes: [
      // The home address, such as the web site root, opens the Alarms tab.
      GoRoute(path: '/', redirect: (context, state) => AlarmsScreen.path),
      // The address of this tab before it became Analytics.
      GoRoute(
        path: '/insights',
        redirect: (context, state) => AnalyticsScreen.path,
      ),
      // Each tab keeps its own pages and scroll position while another tab
      // is open.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AlarmsScreen.path,
                builder: (context, state) => const AlarmsScreen(),
                // AlarmEditorScreen.newPath and .pathFor(id). Above the tabs,
                // so they cover the bottom navigation bar.
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) =>
                        _page(context, state, const AlarmEditorScreen()),
                  ),
                  // TonightMixScreen.path. Before the alarm's address, as an id
                  // would match it too.
                  GoRoute(
                    path: 'tonight',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) =>
                        _page(context, state, const TonightMixScreen()),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) => _page(
                      context,
                      state,
                      AlarmEditorScreen(alarmId: state.pathParameters['id']),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: LibraryScreen.path,
                builder: (context, state) => const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AnalyticsScreen.path,
                builder: (context, state) => const AnalyticsScreen(),
              ),
            ],
          ),
        ],
      ),
      // Outside the tabs, so it covers the bottom navigation bar.
      GoRoute(
        path: SettingsScreen.path,
        pageBuilder: (context, state) =>
            _page(context, state, const SettingsScreen()),
      ),
      // Above Settings, whose switch opens it.
      GoRoute(
        path: BedtimeReminderScreen.path,
        pageBuilder: (context, state) =>
            _page(context, state, const BedtimeReminderScreen()),
      ),
      // Above everything: the first saved alarm, the card on Alarms and a
      // Settings row open it.
      GoRoute(
        path: AlarmPermissionsScreen.path,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            _page(context, state, const AlarmPermissionsScreen()),
      ),
      // Above Settings, whose Credits row opens it.
      GoRoute(
        path: CreditsScreen.path,
        pageBuilder: (context, state) =>
            _page(context, state, const CreditsScreen()),
      ),
      // Above everything, while an alarm rings. The app opens it.
      GoRoute(
        path: RingingScreen.path,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            _page(context, state, const RingingScreen()),
      ),
      // In the place of the ringing page, after a Stop. The app opens it.
      GoRoute(
        path: MorningCardScreen.path,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            _page(context, state, const MorningCardScreen()),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Opens the ringing page above everything. It takes the place of a Morning
/// card, whose question is gone by then, so no old card waits below the ring.
/// One that is open already stays, and shows the new ring.
Future<void> openRingingPage(GoRouter router) async {
  final open = _topPage(router);
  if (open == RingingScreen.path) return;
  await (open == MorningCardScreen.path
      ? router.pushReplacement(RingingScreen.path)
      : router.push(RingingScreen.path));
}

/// Closes the ringing page after its ring: for the Morning [card] that a Stop
/// left, or else for the page below.
void leaveRingingPage(GoRouter router, {required bool card}) {
  if (_topPage(router) != RingingScreen.path) return;
  if (!router.canPop()) {
    router.go(card ? MorningCardScreen.path : AlarmsScreen.path);
  } else if (card) {
    unawaited(router.pushReplacement(MorningCardScreen.path));
  } else {
    router.pop();
  }
}

/// The address of the page above all others.
String? _topPage(GoRouter router) {
  final pages = router.routerDelegate.currentConfiguration;
  return pages.isEmpty ? null : pages.last.matchedLocation;
}

/// A page above the tabs: it comes in with the platform's transition, or at
/// once when the platform asks for less motion.
Page<void> _page(BuildContext context, GoRouterState state, Widget child) =>
    Motion.reduceMotion(context)
    ? NoTransitionPage<void>(key: state.pageKey, child: child)
    : MaterialPage<void>(key: state.pageKey, child: child);

/// The frame around the tabs: the open tab, with the tabs in a bar across
/// the bottom on a phone, and on a wide screen in a panel at the left, with
/// the wordmark and Settings.
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  /// The place of the Analytics tab in [_destinations].
  static const _analyticsTab = 2;

  // Same order as the branches in [routerProvider].
  static List<NavDestination> get _destinations => [
    NavDestination(
      icon: Icons.alarm_outlined,
      selectedIcon: Icons.alarm,
      label: tr.tabAlarms,
    ),
    NavDestination(
      icon: Icons.library_music_outlined,
      selectedIcon: Icons.library_music,
      label: tr.tabLibrary,
    ),
    NavDestination(
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
      label: tr.tabAnalytics,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = Layout.isWide(context);
    void select(int index) {
      // Analytics reads the log again each time its tab opens.
      if (index == _analyticsTab) ref.invalidate(analyticsProvider);
      navigationShell.goBranch(
        index,
        // Tapping the open tab again goes back to its first page.
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    return PageScaffold(
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WakemixSidePanel(
                  header: const Wordmark(),
                  selectedIndex: navigationShell.currentIndex,
                  onSelected: select,
                  destinations: _destinations,
                  footer: NavDestination(
                    icon: Icons.settings_outlined,
                    selectedIcon: Icons.settings,
                    label: tr.settings,
                  ),
                  // `push` keeps the tabs below, so Back returns to the same
                  // tab.
                  onFooter: () => unawaited(context.push(SettingsScreen.path)),
                ),
                Expanded(child: navigationShell),
              ],
            )
          : navigationShell,
      bottomNavigationBar: wide
          ? null
          : WakemixNavBar(
              selectedIndex: navigationShell.currentIndex,
              onSelected: select,
              destinations: _destinations,
            ),
    );
  }
}
