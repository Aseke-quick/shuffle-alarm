import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/clip_rule.dart';
import 'package:shuffle_alarm/core/fallback_tone.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/library_manifest.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/features/alarms/alarm_texts.dart';

void main() {
  // The app reads the library from its assets.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseLibraryManifest', () {
    test('reads every value of each clip, in the order of the manifest', () {
      final entries = parseLibraryManifest(
        _manifest([
          _entry(),
          _entry(id: 'beat', file: 'lo-fi/beat.wav', durationSec: 16.123456),
        ]),
      );

      expect(entries, [
        const LibraryEntry(
          id: 'calm',
          title: 'Calm',
          artist: 'Wakemix',
          genre: 'acoustic',
          intensity: 1,
          file: 'acoustic/calm.wav',
          duration: Duration(seconds: 21, milliseconds: 500),
          license: 'original',
          sourceUrl: 'docs/music_proof/calm.md',
          attribution: '"Calm" by Wakemix',
        ),
        const LibraryEntry(
          id: 'beat',
          title: 'Calm',
          artist: 'Wakemix',
          genre: 'acoustic',
          intensity: 1,
          file: 'lo-fi/beat.wav',
          duration: Duration(seconds: 16, microseconds: 123456),
          license: 'original',
          sourceUrl: 'docs/music_proof/calm.md',
          attribution: '"Calm" by Wakemix',
        ),
      ]);
    });

    test('rejects a clip with a value that is missing, empty or wrong', () {
      final broken = <String, Map<String, Object?>>{
        for (final key in _entry().keys) 'no $key': _entry()..remove(key),
        for (final key in _entry().keys) 'empty $key': _entry()..[key] = '',
        'a number as the title': _entry()..['title'] = 7,
        'intensity 0': _entry(intensity: 0),
        'intensity 4': _entry(intensity: 4),
        'intensity 2.5': _entry(intensity: 2.5),
        'intensity as text': _entry(intensity: '2'),
        'a duration of 0': _entry(durationSec: 0),
        'a negative duration': _entry(durationSec: -1),
        'a duration as text': _entry(durationSec: '20'),
      };

      for (final MapEntry(key: what, value: entry) in broken.entries) {
        expect(
          () => parseLibraryManifest(_manifest([entry])),
          throwsFormatException,
          reason: what,
        );
      }
    });

    test('rejects two clips with the same id', () {
      expect(
        () => parseLibraryManifest(
          _manifest([_entry(), _entry(file: 'lo-fi/calm.wav')]),
        ),
        throwsFormatException,
      );
    });

    test('rejects what is not a manifest', () {
      for (final text in [
        '[]',
        '{}',
        '{"sounds": {}}',
        '{"sounds": ["calm"]}',
        'not JSON',
      ]) {
        expect(
          () => parseLibraryManifest(text),
          throwsFormatException,
          reason: text,
        );
      }
    });
  });

  group('LibraryEntry', () {
    test('is a built-in sound whose audio is its asset', () {
      final [entry] = parseLibraryManifest(_manifest([_entry()]));

      expect(entry.assetPath, 'assets/library/acoustic/calm.wav');
      expect(
        entry.toStoredSound(),
        StoredSound(
          Sound(
            id: 'calm',
            title: 'Calm',
            source: SoundSource.builtin,
            genre: 'acoustic',
            intensity: 1,
            duration: const Duration(seconds: 21, milliseconds: 500),
          ),
          audioPath: 'assets/library/acoustic/calm.wav',
        ),
      );
    });
  });

  group('The library in assets/library', () {
    late List<LibraryEntry> library;

    setUpAll(() {
      library = parseLibraryManifest(File(libraryManifest).readAsStringSync());
    });

    test('is in the app: its manifest and every clip', () async {
      expect(await loadLibraryManifest(rootBundle), library);
      for (final entry in library) {
        for (final file in {entry.file, _iosFile(entry)}) {
          final audio = await rootBundle.load('$libraryFolder/$file');
          expect(audio.lengthInBytes, greaterThan(44), reason: file);
        }
      }
    });

    test('has a clip for every audio file in its folder', () {
      final files = {
        for (final file in Directory(libraryFolder).listSync(recursive: true))
          // Finder leaves a .DS_Store in a folder it showed.
          if (file is File && !file.path.endsWith('.DS_Store'))
            file.path.replaceAll(r'\', '/').substring(libraryFolder.length + 1),
      }..remove('manifest.json');

      expect(files, {
        for (final entry in library) ...{entry.file, _iosFile(entry)},
      });
    });

    test('has only licenses that the product rules allow', () {
      // CLAUDE.md: our own clips, CC0 and CC BY 4.0, by their SPDX ids.
      for (final entry in library) {
        expect(
          entry.license,
          isIn(['original', 'CC0-1.0', 'CC-BY-4.0']),
          reason: entry.id,
        );
      }
    });

    test('has clips of at most 29 s, as long as the manifest says', () {
      for (final entry in library) {
        expect(
          entry.duration,
          lessThanOrEqualTo(ClipWindow.maxBuiltinLength),
          reason: entry.file,
        );
        // What tool/prepare_audio.sh writes: 160 kbit/s MP3, and 16-bit mono
        // samples at 44.1 kHz for the iPhone.
        final seconds = entry.duration.inMilliseconds / 1000;
        if (entry.file.endsWith('.wav')) {
          // The synthesized ones: 16-bit mono samples at 22.05 kHz.
          final wav = File(entry.assetPath).lengthSync() / (22050 * 2);
          expect(wav, closeTo(seconds, 0.1), reason: entry.file);
          continue;
        }
        final mp3 = File(entry.assetPath).lengthSync() / (160000 / 8);
        final caf =
            File('$libraryFolder/${_iosFile(entry)}').lengthSync() /
            (44100 * 2);
        expect(mp3, closeTo(seconds, 0.1), reason: entry.file);
        expect(caf, closeTo(seconds, 0.1), reason: _iosFile(entry));
      }
    });

    test('has a gentle, a medium and a strong clip in each genre', () {
      final levels = <String, Set<int>>{};
      for (final entry in library) {
        (levels[entry.genre] ??= {}).add(entry.intensity);
      }

      expect(levels.values, everyElement({1, 2, 3}));
    });

    test('has no clip with the id of the tone that rings without sounds', () {
      expect(
        library.map((entry) => entry.id),
        isNot(contains(fallbackTone.id)),
      );
    });

    test('has ids and genres that are lowercase words with hyphens', () {
      final words = RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$');
      for (final entry in library) {
        expect(entry.id, matches(words));
        expect(entry.genre, matches(words));
      }
    });

    test('has genres that read well as the editor shows them', () {
      final names = {for (final entry in library) genreName(entry.genre)};

      expect(names, unorderedEquals(['Acoustic', 'Electronic', 'Lo-fi']));
    });
  });
}

/// One sound of a manifest with every value set, and the values given.
Map<String, Object?> _entry({
  String id = 'calm',
  Object? intensity = 1,
  String file = 'acoustic/calm.wav',
  Object? durationSec = 21.5,
}) => {
  'id': id,
  'title': 'Calm',
  'artist': 'Wakemix',
  'genre': 'acoustic',
  'intensity': intensity,
  'file': file,
  'durationSec': durationSec,
  'license': 'original',
  'sourceUrl': 'docs/music_proof/calm.md',
  'attribution': '"Calm" by Wakemix',
};

String _manifest(List<Map<String, Object?>> sounds) =>
    jsonEncode({'sounds': sounds});

/// The file of the clip of [entry] on an iPhone, in the library's folder.
String _iosFile(LibraryEntry entry) {
  if (!entry.file.endsWith('.mp3')) return entry.file;
  final [genre, name] = entry.file.split('/');
  return '$genre/ios/${name.replaceFirst('.mp3', '.caf')}';
}
