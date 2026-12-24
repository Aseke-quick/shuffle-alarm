import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/fonts.dart';
import 'package:shuffle_alarm/design/theme.dart';
import 'package:shuffle_alarm/design/tokens.dart';

import 'design_app.dart';

void main() {
  for (final (name, theme, colors) in [
    ('dark', WakemixTheme.dark, WakemixColors.dark),
    ('light', WakemixTheme.light, WakemixColors.light),
  ]) {
    group('The $name theme', () {
      test('is Material 3, with 48 dp touch targets on every platform', () {
        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, colors.brightness);
        expect(theme.visualDensity, VisualDensity.standard);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      });

      test('writes text in Geist, with the wght axis set to the weight', () {
        final text = theme.textTheme;
        final type = theme.extension<WakemixType>()!;
        for (final (role, style) in [
          ('bodyLarge', text.bodyLarge!),
          ('bodyMedium', text.bodyMedium!),
          ('bodySmall', text.bodySmall!),
          ('labelMedium', text.labelMedium!),
          ('labelSmall', text.labelSmall!),
          ('meta', type.meta),
          ('caption', type.caption),
        ]) {
          expect(style.fontFamily, WakemixFonts.text, reason: role);
          expect(style.fontVariations, [
            FontVariation('wght', style.fontWeight!.value.toDouble()),
          ], reason: role);
        }
      });

      test('writes titles and buttons in the heading font', () {
        final text = theme.textTheme;
        for (final style in [
          text.headlineLarge,
          text.headlineMedium,
          text.titleLarge,
          text.titleMedium,
          text.titleSmall,
          text.labelLarge,
          theme.appBarTheme.titleTextStyle,
          theme.filledButtonTheme.style!.textStyle!.resolve({}),
        ]) {
          expect(style!.fontFamily, WakemixFonts.heading);
          // Digits, Cyrillic and the letters of Kazakh are in it; anything
          // else comes from Geist.
          expect(style.fontFamilyFallback, contains(WakemixFonts.text));
        }
      });

      test('writes times in the numerals, and AM in the heading font', () {
        final text = theme.textTheme;
        for (final style in [
          text.displayLarge,
          text.displayMedium,
          text.displaySmall,
          text.headlineSmall,
        ]) {
          expect(style!.fontFamily, WakemixFonts.numerals);
          expect(style.fontFamilyFallback!.first, WakemixFonts.heading);
        }
      });

      test('has the type scale of the tokens', () {
        final text = theme.textTheme;
        final type = theme.extension<WakemixType>()!;
        expect(text.displayLarge!.fontSize, TypeScale.hero);
        expect(text.headlineLarge!.fontSize, TypeScale.page);
        expect(text.headlineMedium!.fontSize, TypeScale.figure);
        expect(text.headlineSmall!.fontSize, TypeScale.rowTime);
        expect(text.bodyMedium!.fontSize, TypeScale.body);
        expect(text.labelMedium!.fontSize, TypeScale.label);
        expect(type.meta.fontSize, TypeScale.label);
        expect(type.caption.fontSize, TypeScale.label);
        for (final MapEntry(key: role, value: style) in _roles(text).entries) {
          expect(
            style.fontSize,
            greaterThanOrEqualTo(TypeScale.caption),
            reason: role,
          );
        }
      });

      test('themes the switch from the tokens', () {
        final switches = theme.switchTheme;
        const on = {WidgetState.selected};
        const off = <WidgetState>{};
        expect(switches.trackColor!.resolve(on), colors.accent);
        expect(switches.thumbColor!.resolve(on), colors.onAccent);
        expect(switches.trackColor!.resolve(off), colors.surfaceHigh);
        expect(switches.thumbColor!.resolve(off), colors.textMuted);
        expect(switches.trackOutlineColor!.resolve(off), colors.textMuted);
      });

      test('themes chips, buttons and app bars from the tokens', () {
        expect(
          theme.chipTheme.color!.resolve({WidgetState.selected}),
          colors.accent,
        );
        expect(theme.chipTheme.color!.resolve({}), colors.surface);
        expect(theme.chipTheme.shape, _key);
        final label = theme.inputDecorationTheme.floatingLabelStyle!;
        expect(
          WidgetStateProperty.resolveAs(label, {WidgetState.focused}).color,
          colors.accentText,
        );
        expect(
          WidgetStateProperty.resolveAs(label, {}).color,
          colors.textMuted,
        );
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, 0);
        // The light of the ringing page shows through the bar.
        expect(theme.appBarTheme.backgroundColor, Colors.transparent);
        final filled = theme.filledButtonTheme.style!;
        expect(filled.backgroundColor!.resolve({}), colors.accent);
        expect(filled.foregroundColor!.resolve({}), colors.onAccent);
        expect(filled.shape!.resolve({}), _key);
        final outlined = theme.outlinedButtonTheme.style!;
        expect(outlined.backgroundColor!.resolve({}), colors.surface);
        expect(outlined.side!.resolve({})!.color, colors.accentText);
        expect(outlined.shape!.resolve({}), _key);
      });

      testWidgets('writes a chip label in the text color of its fill', (
        tester,
      ) async {
        await pumpDesign(
          tester,
          Wrap(
            children: [
              FilterChip(
                label: const Text('Lo-fi'),
                selected: true,
                onSelected: (_) {},
              ),
              FilterChip(label: const Text('Acoustic'), onSelected: (_) {}),
            ],
          ),
          brightness: colors.brightness,
        );

        Color? labelColor(String label) => tester
            .widget<RichText>(
              find.descendant(
                of: find.text(label),
                matching: find.byType(RichText),
              ),
            )
            .text
            .style
            ?.color;
        // The pairs of contrast_test.dart: text on the accent, and text on
        // a panel.
        expect(labelColor('Lo-fi'), colors.onAccent);
        expect(labelColor('Acoustic'), colors.text);
      });
    });
  }
}

/// The shape of chips and small buttons.
const _key = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(Corners.key)),
);

Map<String, TextStyle> _roles(TextTheme text) => {
  'displayLarge': text.displayLarge!,
  'displayMedium': text.displayMedium!,
  'displaySmall': text.displaySmall!,
  'headlineLarge': text.headlineLarge!,
  'headlineMedium': text.headlineMedium!,
  'headlineSmall': text.headlineSmall!,
  'titleLarge': text.titleLarge!,
  'titleMedium': text.titleMedium!,
  'titleSmall': text.titleSmall!,
  'bodyLarge': text.bodyLarge!,
  'bodyMedium': text.bodyMedium!,
  'bodySmall': text.bodySmall!,
  'labelLarge': text.labelLarge!,
  'labelMedium': text.labelMedium!,
  'labelSmall': text.labelSmall!,
};
