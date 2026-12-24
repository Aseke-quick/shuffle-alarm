import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_licenses.dart';

void main() {
  late Directory root;
  late Directory library;
  late Directory proof;

  setUp(() {
    root = Directory.systemTemp.createTempSync('licenses');
    library = Directory('${root.path}/library')..createSync();
    proof = Directory('${root.path}/proof')..createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  Map<String, Object?> entry({
    String id = 'a',
    String file = 'pop/a.mp3',
    String license = 'CC0',
    num duration = 20,
  }) => {
    'id': id,
    'title': 'T',
    'artist': 'A',
    'genre': 'pop',
    'intensity': 1,
    'file': file,
    'durationSec': duration,
    'license': license,
    'sourceUrl': 'https://example.com',
    'attribution': 'x',
  };

  void write(
    List<Map<String, Object?>> sounds, {
    List<String> files = const [],
  }) {
    File('${library.path}/manifest.json')
        .writeAsStringSync(jsonEncode({'sounds': sounds}));
    for (final f in files) {
      File('${library.path}/$f')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0]);
    }
  }

  List<String> check({double? length}) =>
      checkLibrary(library, proof, probe: (_) => length);

  void proofFor(String id) =>
      File('${proof.path}/$id.md').writeAsStringSync('x');

  test('a clean library passes', () {
    write([entry()], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    proofFor('a');
    expect(check(), isEmpty);
  });

  test(
    'an audio file without an entry fails, its copy for the iPhone is fine',
    () {
      write([entry()], files: ['pop/a.mp3', 'pop/ios/a.caf', 'pop/stray.mp3']);
      proofFor('a');
      expect(check(), [
        'pop/stray.mp3: audio file without an entry in manifest.json',
      ]);
    },
  );

  test('an MP3 without its copy for the iPhone fails', () {
    write([entry()], files: ['pop/a.mp3']);
    proofFor('a');
    expect(check(), ['a: file pop/ios/a.caf for the iPhone does not exist']);
  });

  test('a disallowed license fails', () {
    for (final license in ['CC BY-NC 4.0', 'CC BY-ND 4.0', 'free for videos']) {
      write([entry(license: license)], files: ['pop/a.mp3', 'pop/ios/a.caf']);
      proofFor('a');
      expect(check().single, contains('is not allowed'), reason: license);
    }
  });

  test('CC BY 4.0, cc0 and original are allowed; custom needs a sentence', () {
    write(
      [
        entry(license: 'CC BY 4.0'),
        entry(id: 'b', file: 'pop/b.mp3', license: 'original'),
        entry(id: 'c', file: 'pop/c.mp3', license: 'custom: free in apps'),
      ],
      files: [
        for (final id in ['a', 'b', 'c']) ...['pop/$id.mp3', 'pop/ios/$id.caf'],
      ],
    );
    proofFor('a');
    proofFor('c');
    expect(check(), isEmpty);
    write([entry(license: 'custom:')], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    expect(check(), contains(contains('is not allowed')));
  });

  test('a licensed track needs a proof file, an original one does not', () {
    write([entry()], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    expect(check().single, contains('no proof file'));
    write([entry(license: 'original')], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    expect(check(), isEmpty);
  });

  test('a clip over 29 s fails, by the manifest and by the file', () {
    write([entry(duration: 29.5)], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    proofFor('a');
    expect(check().single, contains('over 29'));
    write([entry()], files: ['pop/a.mp3', 'pop/ios/a.caf']);
    expect(
      check(length: 30.2),
      unorderedEquals([
        'pop/a.mp3: 30.20 s is over 29.0 s',
        'pop/ios/a.caf: 30.20 s is over 29.0 s',
      ]),
    );
    expect(check(length: 29), isEmpty);
  });

  test('an entry without a file, or with a missing field, fails', () {
    write([entry()..remove('artist')]);
    proofFor('a');
    final problems = check();
    expect(problems, contains('a: "artist" is missing'));
    expect(problems, contains('a: file pop/a.mp3 does not exist'));
  });

  test('a WAV header gives the real length', () {
    final wav = File('${library.path}/x.wav');
    final pcm = List.filled(44100 * 2 * 30, 0);
    final header = ByteData(44)
      ..setUint32(16, 16, Endian.little)
      ..setUint32(28, 44100 * 2, Endian.little)
      ..setUint32(40, pcm.length, Endian.little);
    final bytes = [
      ...'RIFF'.codeUnits,
      0,
      0,
      0,
      0,
      ...'WAVE'.codeUnits,
      ...'fmt '.codeUnits,
      ...header.buffer.asUint8List(16, 20),
      ...'data'.codeUnits,
      ...header.buffer.asUint8List(40, 4),
      ...pcm,
    ];
    wav.writeAsBytesSync(bytes);
    expect(probeDuration(wav), closeTo(30, 0.01));
  });

  test('the real library of the repo passes', () {
    expect(
      checkLibrary(Directory('assets/library'), Directory('docs/music_proof')),
      isEmpty,
    );
  });
}
