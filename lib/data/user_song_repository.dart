import 'dart:typed_data';

import 'package:drift/drift.dart';

import 'package:shuffle_alarm/data/database.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';

/// The prefix of the `audioPath` of an imported song: `user:<sound id>`. The
/// sound player asks for the bytes of such a path instead of an asset.
const userAudioPrefix = 'user:';

/// The `audioPath` of the imported song [soundId].
String userAudioPath(String soundId) => '$userAudioPrefix$soundId';

/// The imported songs: each is a sound (source `user`) with its audio file,
/// which never leaves the device.
class UserSongRepository {
  UserSongRepository(this._db);

  final AppDatabase _db;

  /// Saves [song] (its `audioPath` should be [userAudioPath]) with its audio
  /// [bytes], in one step.
  Future<void> add(StoredSound song, Uint8List bytes) =>
      _db.transaction(() async {
        await SoundRepository(_db).save(song);
        await _db
            .into(_db.userAudios)
            .insertOnConflictUpdate(
              UserAudiosCompanion.insert(soundId: song.sound.id, bytes: bytes),
            );
      });

  /// The audio file of [soundId], or null if there is none.
  Future<Uint8List?> bytes(String soundId) async {
    final row = await (_db.select(
      _db.userAudios,
    )..where((audio) => audio.soundId.equals(soundId))).getSingleOrNull();
    return row?.bytes;
  }

  /// The audio file behind [audioPath] (`user:<id>`), or null.
  Future<Uint8List?> bytesOfPath(String audioPath) =>
      audioPath.startsWith(userAudioPrefix)
      ? bytes(audioPath.substring(userAudioPrefix.length))
      : Future.value();

  /// Deletes the song and its audio (the audio goes with the sound).
  Future<void> remove(String soundId) => SoundRepository(_db).delete(soundId);
}
