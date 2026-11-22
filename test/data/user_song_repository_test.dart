import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/database.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/data/user_song_repository.dart';

import 'memory_database.dart';

void main() {
  late AppDatabase db;
  late UserSongRepository songs;

  final song = StoredSound(
    Sound(
      id: 'abc',
      title: 'My song',
      source: SoundSource.user,
      genre: 'my songs',
      intensity: 2,
      duration: const Duration(minutes: 3),
      clipStart: const Duration(seconds: 75),
    ),
    audioPath: userAudioPath('abc'),
  );

  setUp(() {
    db = memoryDatabase();
    songs = UserSongRepository(db);
  });

  tearDown(() => db.close());

  test('keeps the song and its audio file', () async {
    await songs.add(song, Uint8List.fromList([1, 2, 3]));

    expect(await SoundRepository(db).byId('abc'), song);
    expect(await songs.bytes('abc'), [1, 2, 3]);
    expect(await songs.bytesOfPath('user:abc'), [1, 2, 3]);
  });

  test('has no audio for an unknown song or a built-in path', () async {
    expect(await songs.bytes('nope'), isNull);
    expect(await songs.bytesOfPath('assets/library/jazz/a.wav'), isNull);
  });

  test('removing the song removes its audio too', () async {
    await songs.add(song, Uint8List.fromList([1]));

    await songs.remove('abc');

    expect(await SoundRepository(db).byId('abc'), isNull);
    expect(await songs.bytes('abc'), isNull);
  });
}
