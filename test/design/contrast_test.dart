import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/theme.dart';
import 'package:shuffle_alarm/design/tokens.dart';

/// The contrast rule of the design: every text on its background meets WCAG
/// AA, 4.5:1; non-text parts that show a control or its state, such as switch
/// tracks, 3:1. Text that marks an alarm as off (`textDisabled`) and the
/// hairlines (`outline`) are exempt, and so are the bars of the ringing page:
/// the name of the sound stands below them.
void main() {
  test('the contrast ratio is worked out as WCAG 2.2 says', () {
    expect(_contrast(const Color(0xFF000000), const Color(0xFFFFFFFF)), 21);
    expect(_contrast(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)), 1);
    // Mid grey on white, a known value: 4.48:1, just below AA.
    expect(
      _contrast(const Color(0xFF777777), const Color(0xFFFFFFFF)),
      closeTo(4.48, 0.01),
    );
  });

  for (final (name, colors) in [
    ('dark', WakemixColors.dark),
    ('light', WakemixColors.light),
  ]) {
    group('The $name colors', () {
      final c = colors;
      // The page, a panel, and the two quiet fills.
      final fills = {
        'the page': c.background,
        'a panel': c.surface,
        'a tinted panel': c.tint,
        'a purple panel': c.tintAlt,
        // The light around the record, at its strongest.
        'the ringing page': Color.alphaBlend(c.glow, c.background),
      };

      test('give text a contrast of 4.5:1 on each background', () {
        for (final (what, text, background) in [
          ('text on the accent', c.onAccent, c.accent),
          ('text on an error fill', c.onAccent, c.danger),
          ('a snack bar or tooltip', c.background, c.text),
          for (final MapEntry(key: where, value: fill) in fills.entries) ...[
            ('text on $where', c.text, fill),
            ('meta text on $where', c.textMuted, fill),
            ('accent text on $where', c.accentText, fill),
            ('an error on $where', c.danger, fill),
          ],
          // The cover of the next alarm has no meta text and no accent text.
          ('text on the cover, at its left', c.text, c.coverStart),
          ('text on the cover, at the record', c.text, c.coverEnd),
          for (final mark in MorningMark.values)
            ('a day that is $mark', c.morning(mark), c.morningFill(mark)),
          for (final intensity in [1, 2, 3]) ...[
            (
              'text on a sound card',
              WakemixColors.onStrength,
              WakemixColors.strengthFill(intensity),
            ),
            (
              'meta text on a sound card',
              Color.alphaBlend(
                WakemixColors.onStrengthMuted,
                WakemixColors.strengthFill(intensity),
              ),
              WakemixColors.strengthFill(intensity),
            ),
          ],
        ]) {
          expect(
            _contrast(text, background),
            greaterThanOrEqualTo(4.5),
            reason: '$what: $text on $background',
          );
        }
      });

      test('give controls and their states a contrast of 3:1', () {
        for (final (what, part, background) in [
          ('the thumb of a switch that is on', c.onAccent, c.accent),
          ('the thumb of a switch that is off', c.textMuted, c.surfaceHigh),
          for (final MapEntry(key: where, value: fill) in fills.entries) ...[
            ('a switch or key that is on, on $where', c.accent, fill),
            ('the border of a switch or an input on $where', c.textMuted, fill),
            ('the outline of a button on $where', c.accentText, fill),
          ],
          // The bars of a mix and of the Library lie on the page or a panel.
          for (final fill in [c.background, c.surface])
            for (final intensity in [1, 2, 3])
              (
                'the mark of a sound of strength $intensity',
                c.strength(intensity),
                fill,
              ),
          for (final mark in MorningMark.values)
            ('the sign and the bar of $mark', c.morning(mark), c.surface),
        ]) {
          expect(
            _contrast(part, background),
            greaterThanOrEqualTo(3),
            reason: '$what: $part on $background',
          );
        }
      });
    });
  }

  test('the themes give Material the tested colors', () {
    for (final (theme, colors) in [
      (WakemixTheme.dark, WakemixColors.dark),
      (WakemixTheme.light, WakemixColors.light),
    ]) {
      final scheme = theme.colorScheme;
      expect(scheme.brightness, colors.brightness);
      expect(theme.scaffoldBackgroundColor, colors.background);
      expect(scheme.surface, colors.background);
      expect(scheme.onSurface, colors.text);
      expect(scheme.onSurfaceVariant, colors.textMuted);
      expect(scheme.primary, colors.accent);
      expect(scheme.onPrimary, colors.onAccent);
      expect(scheme.error, colors.danger);
      // Material draws the borders of fields, chips and switches in
      // `outline`, so it must be the tested control color.
      expect(scheme.outline, colors.textMuted);
      expect(scheme.outlineVariant, colors.outline);
      expect(theme.extension<WakemixColors>(), colors);
    }
  });

  test('the look is Vinyl: a coral accent on plum or blush, never pure black '
      'or white', () {
    // What the user chose on 2026-12-24 (docs/DECISIONS.md, "Vinyl").
    expect(WakemixColors.dark.background, isNot(const Color(0xFF000000)));
    expect(WakemixColors.light.background, isNot(const Color(0xFFFFFFFF)));
    for (final colors in [WakemixColors.dark, WakemixColors.light]) {
      final hue = HSLColor.fromColor(colors.accent).hue;
      expect(hue, inInclusiveRange(0, 20), reason: '${colors.accent}');
    }
  });
}

/// The WCAG contrast ratio of [a] and [b], from 1 to 21.
double _contrast(Color a, Color b) {
  final (la, lb) = (_luminance(a), _luminance(b));
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The relative luminance of [color], as WCAG defines it.
double _luminance(Color color) {
  double linear(double channel) => channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(color.r) +
      0.7152 * linear(color.g) +
      0.0722 * linear(color.b);
}
