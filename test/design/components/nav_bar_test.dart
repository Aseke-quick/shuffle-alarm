import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/nav_bar.dart';
import 'package:shuffle_alarm/design/tokens.dart';

import '../design_app.dart';

void main() {
  testWidgets('marks the open tab with the accent and a bar above it', (
    tester,
  ) async {
    await _pumpBar(tester, selected: 1);

    const colors = WakemixColors.dark;
    expect(_labelColor(tester, 'Library'), colors.accentText);
    expect(_labelColor(tester, 'Alarms'), colors.textMuted);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.library_music)).color,
      colors.accentText,
    );
    final bars = [
      for (final bar in tester.widgetList<AnimatedContainer>(
        find.byType(AnimatedContainer),
      ))
        (bar.decoration! as BoxDecoration).color,
    ];
    expect(bars[1], colors.accent);
    expect(bars[0]!.a, 0);
    expect(bars[2]!.a, 0);
  });

  testWidgets('a tap opens a tab', (tester) async {
    final opened = await _pumpBar(tester, selected: 0);

    await tester.tap(find.text('Insights'));
    expect(opened, [2]);
  });

  testWidgets('is flat across the bottom, with a hairline above it', (
    tester,
  ) async {
    await _pumpBar(tester, selected: 0);

    final bar = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(WakemixNavBar),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = bar.decoration as BoxDecoration;
    expect(decoration.borderRadius, isNull);
    expect(decoration.boxShadow, isNull);
    expect(
      decoration.border,
      Border(top: BorderSide(color: WakemixColors.dark.outline)),
    );
  });

  testWidgets(
    'each tab is a button for screen readers, the open one selected',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpBar(tester, selected: 0);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Alarms')),
        matchesSemantics(
          label: 'Alarms',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Library')),
        matchesSemantics(
          label: 'Library',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    },
  );

  group('The side panel', () {
    testWidgets('has the header, the tabs, and the footer at the bottom', (
      tester,
    ) async {
      setScreenSize(tester, const Size(1280, 800));
      final opened = await _pumpPanel(tester, selected: 1);

      expect(
        tester.getSize(find.byType(WakemixSidePanel)),
        const Size(Layout.sidePanelWidth, 800),
      );
      const colors = WakemixColors.dark;
      expect(_labelColor(tester, 'Library'), colors.accentText);
      expect(_labelColor(tester, 'Alarms'), colors.text);
      final tops = [
        for (final text in ['wakemix', 'Alarms', 'Library', 'Insights'])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(tester.getTopLeft(find.text('Settings')).dy, greaterThan(700));

      await tester.tap(find.text('Insights'));
      await tester.tap(find.text('Settings'));
      expect(opened, [2, -1]);
    });

    testWidgets('scrolls in a low window with large text', (tester) async {
      setScreenSize(tester, const Size(1000, 320));
      setTextScale(tester, 2);
      final opened = await _pumpPanel(tester, selected: 0);

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Settings'));
      await tester.tap(find.text('Settings'));
      expect(opened, [-1]);
    });

    testWidgets('its tabs are buttons for screen readers, Settings no tab', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setScreenSize(tester, const Size(1280, 800));
      await _pumpPanel(tester, selected: 0);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Alarms')),
        matchesSemantics(
          label: 'Alarms',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Settings')),
        matchesSemantics(label: 'Settings', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  });
}

Future<List<int>> _pumpBar(WidgetTester tester, {required int selected}) async {
  final opened = <int>[];
  await pumpDesign(
    tester,
    Align(
      alignment: Alignment.bottomCenter,
      child: WakemixNavBar(
        selectedIndex: selected,
        onSelected: opened.add,
        destinations: _tabs,
      ),
    ),
  );
  return opened;
}

Color? _labelColor(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style!.color;

/// Shows the side panel, and returns the tabs it opens; -1 is the footer.
Future<List<int>> _pumpPanel(
  WidgetTester tester, {
  required int selected,
}) async {
  final opened = <int>[];
  await pumpDesign(
    tester,
    Row(
      children: [
        WakemixSidePanel(
          header: const Text('wakemix'),
          destinations: _tabs,
          selectedIndex: selected,
          onSelected: opened.add,
          footer: const NavDestination(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: 'Settings',
          ),
          onFooter: () => opened.add(-1),
        ),
      ],
    ),
  );
  return opened;
}

const _tabs = [
  NavDestination(
    icon: Icons.alarm_outlined,
    selectedIcon: Icons.alarm,
    label: 'Alarms',
  ),
  NavDestination(
    icon: Icons.library_music_outlined,
    selectedIcon: Icons.library_music,
    label: 'Library',
  ),
  NavDestination(
    icon: Icons.insights_outlined,
    selectedIcon: Icons.insights,
    label: 'Insights',
  ),
];
