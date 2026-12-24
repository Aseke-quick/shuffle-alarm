// Checks the bundled audio against the rules of CLAUDE.md (task 3.5):
//
//   dart run tool/check_licenses.dart
//
// Fails (exit 1) and lists every problem if an audio file has no entry in
// assets/library/manifest.json, an entry has no file, a license is not
// allowed, a clip is longer than 29 s, or a licensed (not `original`) track
// has no proof file in docs/music_proof/<id>.md (docs/MUSIC_SOURCING.md), or
// an .mp3 has no .caf for the iPhone in the folder `ios` next to it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// The longest bundled clip: iOS AlarmKit takes sounds under 30 s.
const maxClipSeconds = 29.0;

const _audioExtensions = {'.wav', '.mp3', '.caf', '.m4a', '.aiff', '.ogg'};

/// Allowed in the `license` field (compared without case, spaces and dashes).
/// A license that explicitly allows redistribution inside apps is written
/// `custom: <what it says>`, and needs a proof file like any licensed track.
const _allowed = {'original', 'cc0', 'ccby4.0'};

String _normalize(String license) =>
    license.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');

bool _isAllowed(String license) =>
    _allowed.contains(_normalize(license)) ||
    RegExp(r'^custom:\s*\S').hasMatch(license.trim().toLowerCase());

/// The length of the audio file at [file] in seconds, or null if unknown.
typedef DurationProbe = double? Function(File file);

/// The length of a WAV file from its header, else of any file through
/// `ffprobe` if it is installed; null if neither can tell.
double? probeDuration(File file) {
  final name = file.path.toLowerCase();
  if (name.endsWith('.wav')) {
    final bytes = file.readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    var at = 12;
    var byteRate = 0;
    while (at + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(at, at + 4));
      final size = data.getUint32(at + 4, Endian.little);
      if (id == 'fmt ' && at + 20 <= bytes.length) {
        byteRate = data.getUint32(at + 16, Endian.little);
      } else if (id == 'data') {
        final left = bytes.length - (at + 8);
        return byteRate == 0 ? null : (size > left ? left : size) / byteRate;
      }
      at += 8 + size + (size.isOdd ? 1 : 0);
    }
    return null;
  }
  try {
    final result = Process.runSync('ffprobe', [
      '-v',
      'error',
      '-show_entries',
      'format=duration',
      '-of',
      'csv=p=0',
      file.path,
    ]);
    return result.exitCode == 0
        ? double.tryParse((result.stdout as String).trim())
        : null;
  } on ProcessException {
    return null;
  }
}

/// The problems of the library in [libraryDir] (its `manifest.json` and the
/// audio files under it), with proof files in [proofDir]. Empty: all good.
List<String> checkLibrary(
  Directory libraryDir,
  Directory proofDir, {
  DurationProbe probe = probeDuration,
}) {
  final problems = <String>[];
  final manifestFile = File('${libraryDir.path}/manifest.json');
  if (!manifestFile.existsSync()) {
    return ['${manifestFile.path}: missing'];
  }
  final Object? json;
  try {
    json = jsonDecode(manifestFile.readAsStringSync());
  } on FormatException catch (e) {
    return ['manifest.json: not valid JSON (${e.message})'];
  }
  final sounds = json is Map ? json['sounds'] : null;
  if (sounds is! List) return ['manifest.json: "sounds" must be a list'];

  String rel(File f) => f.path
      .substring(libraryDir.path.length)
      .replaceAll(r'\', '/')
      .replaceFirst(RegExp('^/'), '');
  // The same for a clip and its copy for the iPhone.
  String stem(String path) => path
      .replaceFirst(RegExp(r'\.[^./]+$'), '')
      .replaceFirst(RegExp(r'/ios/(?=[^/]+$)'), '/');

  final listed = <String>{};
  final ids = <String>{};
  for (final entry in sounds) {
    if (entry is! Map) {
      problems.add('manifest.json: an entry is not an object');
      continue;
    }
    final id = '${entry['id'] ?? ''}';
    final label = id.isEmpty ? 'an entry without an id' : id;
    if (id.isEmpty) problems.add('manifest.json: $label');
    if (id.isNotEmpty && !ids.add(id)) {
      problems.add('$id: the id is used twice');
    }
    for (final key in const [
      'title',
      'artist',
      'genre',
      'file',
      'license',
      'sourceUrl',
      'attribution',
    ]) {
      if ('${entry[key] ?? ''}'.trim().isEmpty) {
        problems.add('$label: "$key" is missing');
      }
    }
    final license = '${entry['license'] ?? ''}';
    if (license.isNotEmpty && !_isAllowed(license)) {
      problems.add(
        '$label: license "$license" is not allowed (original, CC0, '
        'CC BY 4.0, or "custom: <the sentence>")',
      );
    }
    if (license.isNotEmpty &&
        _isAllowed(license) &&
        _normalize(license) != 'original' &&
        id.isNotEmpty &&
        !File('${proofDir.path}/$id.md').existsSync()) {
      problems.add('$id: no proof file ${proofDir.path}/$id.md');
    }
    final seconds = entry['durationSec'];
    if (seconds is! num || seconds <= 0) {
      problems.add('$label: "durationSec" must be above 0');
    } else if (seconds > maxClipSeconds) {
      problems.add('$label: durationSec $seconds is over $maxClipSeconds s');
    }
    final file = '${entry['file'] ?? ''}';
    if (file.isNotEmpty) {
      listed.add(stem(file));
      if (!File('${libraryDir.path}/$file').existsSync()) {
        problems.add('$label: file $file does not exist');
      }
      if (file.endsWith('.mp3')) {
        final slash = file.lastIndexOf('/') + 1;
        final caf =
            '${file.substring(0, slash)}ios/'
            '${file.substring(slash, file.length - 4)}.caf';
        if (!File('${libraryDir.path}/$caf').existsSync()) {
          problems.add('$label: file $caf for the iPhone does not exist');
        }
      }
    }
  }

  for (final item in libraryDir.listSync(recursive: true)) {
    if (item is! File) continue;
    final path = rel(item);
    final dot = path.lastIndexOf('.');
    if (dot < 0 || !_audioExtensions.contains(path.substring(dot))) continue;
    if (!listed.contains(stem(path))) {
      problems.add('$path: audio file without an entry in manifest.json');
    }
    final length = probe(item);
    if (length != null && length > maxClipSeconds) {
      problems.add(
        '$path: ${length.toStringAsFixed(2)} s is over $maxClipSeconds s',
      );
    }
  }
  return problems;
}

void main(List<String> args) {
  final problems = checkLibrary(
    Directory('assets/library'),
    Directory('docs/music_proof'),
  );
  if (problems.isEmpty) {
    stdout.writeln('Audio license check passed.');
    return;
  }
  stderr
    ..writeln('Audio license check failed:')
    ..writeAll(problems.map((p) => '  - $p'), '\n')
    ..writeln();
  exitCode = 1;
}
