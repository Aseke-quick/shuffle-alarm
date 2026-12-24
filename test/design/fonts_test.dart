import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/font_licenses.dart';
import 'package:shuffle_alarm/design/fonts.dart';

/// The bundled fonts (docs/DECISIONS.md, task 2.2a and "Vinyl"): the files are
/// the ones recorded there, they come with their licenses, and the app
/// registers them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the font files are the ones docs/DECISIONS.md records', () {
    // A changed file needs a new entry there: where it came from, and how
    // it was cut down.
    for (final (path, sha256Hex) in _fonts) {
      final file = File(path);
      expect(
        sha256.convert(file.readAsBytesSync()).toString(),
        sha256Hex,
        reason: path,
      );
    }
  });

  test('the fonts stay within the web download budget of 600 KB', () {
    final bytes = [for (final (path, _) in _fonts) File(path).lengthSync()]
        .reduce((a, b) => a + b);

    expect(bytes, lessThanOrEqualTo(600 * 1000));
  });

  test('each font folder has its license, the same as in the app', () {
    for (final (folder, license) in [
      ('assets/fonts/geist', geistLicense),
      ('assets/fonts/roboto_flex', robotoFlexLicense),
    ]) {
      final text = File('$folder/OFL.txt').readAsStringSync();
      expect(license, text, reason: folder);
      expect(text, contains('SIL Open Font License, Version 1.1'));
      // Without a Reserved Font Name, a cut-down font may keep its name.
      expect(text, isNot(contains('with Reserved Font Name')));
    }
  });

  test('only Geist and Roboto Flex are bundled', () {
    expect(
      {for (final entry in Directory('assets/fonts').listSync()) entry.path},
      {'assets/fonts/geist', 'assets/fonts/roboto_flex'},
    );
  });

  test('the app has the families, and Geist stands in for Roboto', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final families = {
      for (final family in manifest.cast<Map<String, dynamic>>())
        family['family'] as String: [
          for (final font
              in (family['fonts'] as List).cast<Map<String, dynamic>>())
            font['asset'] as String,
        ],
    };

    expect(families, containsPair(WakemixFonts.text, [_geist]));
    expect(families, containsPair(WakemixFonts.heading, [_heading]));
    expect(families, containsPair(WakemixFonts.numerals, [_numerals]));
    // Flutter's web engine downloads Roboto unless the app has a family of
    // that name.
    expect(families, containsPair('Roboto', [_geist]));
  });

  test('registerFontLicenses adds the license of each font once', () async {
    registerFontLicenses();
    registerFontLicenses();

    final fonts = [
      for (final entry in await LicenseRegistry.licenses.toList())
        if (entry.packages.any(const {'Geist', 'Roboto Flex'}.contains)) entry,
    ];

    expect(fonts.map((entry) => entry.packages.toList()), [
      ['Geist'],
      ['Roboto Flex'],
    ]);
    for (final entry in fonts) {
      final text = entry.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    }
  });

  test('style sets the wght axis to the weight, for variable fonts', () {
    final style = WakemixFonts.style(size: 20, weight: FontWeight.w600);

    expect(style.fontWeight, FontWeight.w600);
    expect(style.fontVariations, [const FontVariation('wght', 600)]);
    expect(style.fontFamily, 'Geist');

    final bold = WakemixFonts.weighted(style, FontWeight.w800);
    expect(bold.fontWeight, FontWeight.w800);
    expect(bold.fontVariations, [const FontVariation('wght', 800)]);
  });
}

const _geist = 'assets/fonts/geist/Geist.ttf';
const _heading = 'assets/fonts/roboto_flex/RobotoFlex-Heading.ttf';
const _numerals = 'assets/fonts/roboto_flex/RobotoFlex-Numerals.ttf';

const List<(String, String)> _fonts = [
  (_geist, '73894e0448cae90a92b6c2f8732b7bb9acb7b94c418bff559dad4a18e1de9659'),
  (
    _heading,
    '9fbf2dd6e91374c3e85983fe791a29a3509cc2fbfd4d7f5d28017c378c8bab87',
  ),
  (
    _numerals,
    '9658d2803e0f21f261c81c84d3916e4e0e8abaeddcadc052afd6f61022d949da',
  ),
];
