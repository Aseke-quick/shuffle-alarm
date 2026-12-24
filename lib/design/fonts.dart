import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/font_licenses.dart';

/// The bundled fonts (`pubspec.yaml`, `assets/fonts/`): Geist for text, and
/// two heavy cuts of Roboto Flex for headings and for the big numerals. The
/// app never downloads a font.
abstract final class WakemixFonts {
  /// Geist: descriptions, captions and anything people type. A variable font,
  /// with Cyrillic and the letters of Kazakh.
  static const text = 'Geist';

  /// Titles, buttons and the wordmark: Roboto Flex at one weight (790) and
  /// width (98), with Cyrillic and the letters of Kazakh.
  static const heading = 'RobotoFlexHeading';

  /// The times and the wheels: Roboto Flex, heavier (825) and narrower (88).
  /// It has the digits, the colon and little else.
  static const numerals = 'RobotoFlexNumerals';

  /// A style in [text] at [size] and [weight].
  ///
  /// Geist is a variable font, and some platforms draw one at its default
  /// weight unless the `wght` axis is set too, so [weight] goes into both
  /// `fontWeight` and `fontVariations`.
  static TextStyle style({
    required double size,
    FontWeight weight = FontWeight.w400,
    double? height,
    double? letterSpacing,
    Color? color,
  }) => TextStyle(
    fontFamily: text,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    height: height,
    letterSpacing: letterSpacing,
    color: color,
  );

  /// A style in [heading] at [size].
  static TextStyle headingStyle({
    required double size,
    double height = 1.2,
    Color? color,
  }) => TextStyle(
    fontFamily: heading,
    fontFamilyFallback: const [text],
    fontSize: size,
    // The one weight of the file, so nothing makes it bolder.
    fontWeight: FontWeight.w800,
    height: height,
    letterSpacing: -0.015 * size,
    color: color,
  );

  /// A style in [numerals] at [size]. What is not a digit, such as AM, is in
  /// [heading].
  static TextStyle numeralsStyle({
    required double size,
    double height = 1,
    Color? color,
  }) => TextStyle(
    fontFamily: numerals,
    fontFamilyFallback: const [heading, text],
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: height,
    letterSpacing: 0,
    color: color,
  );

  /// [style] in [text] at [weight], with the `wght` axis set to match (see
  /// [WakemixFonts.style]). Use it instead of `copyWith(fontWeight: ...)`.
  static TextStyle weighted(TextStyle style, FontWeight weight) =>
      style.copyWith(
        fontWeight: weight,
        fontVariations: [FontVariation.weight(weight.value.toDouble())],
      );
}

var _licensesAdded = false;

/// Adds the Open Font Licenses of the bundled fonts to the app's licenses,
/// which the Credits screen (task 3.6) lists. Only the first call does
/// anything.
void registerFontLicenses() {
  if (_licensesAdded) return;
  _licensesAdded = true;
  LicenseRegistry.addLicense(
    () => Stream.fromIterable(const [
      LicenseEntryWithLineBreaks([WakemixFonts.text], geistLicense),
      LicenseEntryWithLineBreaks(['Roboto Flex'], robotoFlexLicense),
    ]),
  );
}
