import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/database.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/data/user_song_repository.dart';
import 'package:shuffle_alarm/features/library/import_song_sheet.dart';
import 'package:shuffle_alarm/platform/providers.dart';

import '../../data/memory_database.dart';
import '../../platform/fake_platform.dart';
import '../alarms/alarms_app.dart';
import '../settings/reminder_app.dart';

void main() {
  late AppDatabase db;
  late FakeSoundPlayer player;

  setUp(() {
    useMemorySettings();
    db = memoryDatabase();
    player = FakeSoundPlayer();
  });

  Future<void> openLibrary(WidgetTester tester) async {
    await openAlarms(
      tester,
      db: db,
      now: wednesdayEvening,
      overrides: [
        soundPlayerProvider.overrideWithValue(player),
        songPickerProvider.overrideWithValue(
          () async => (name: 'Wake up.mp3', bytes: Uint8List.fromList([9, 9])),
        ),
      ],
    );
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
  }

  testWidgets('closes without a song, and stops only its own preview', (
    tester,
  ) async {
    await openLibrary(tester);
    Future<void> open() async {
      await tester.tap(find.text('Add a song'));
      await tester.pumpAndSettle();
    }

    Future<void> close() async {
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(ImportSongSheet), findsNothing);
      expect(tester.takeException(), isNull);
    }

    await open();
    await close();
    expect(player.stopCalls, 0);

    await open();
    await tester.tap(find.text('Choose a file'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview'));
    await tester.pump();
    final before = player.stopCalls;
    await close();
    expect(player.stopCalls, before + 1);
  });

  testWidgets('imports a song: pick a start, preview, save, delete', (
    tester,
  ) async {
    await openLibrary(tester);
    expect(find.text('Add a song'), findsOneWidget);

    await tester.tap(find.text('Add a song'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a file'));
    await tester.pumpAndSettle();

    // The file is 3 min long, so the slider reaches 2:30.
    expect(player.addedAudio, ['user:draft']);
    expect(find.text('Part starts at 0:00'), findsOneWidget);
    expect(find.text('30 s of it plays'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Wake up',
    );

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.max, 150);
    slider.onChanged!(75);
    await tester.pumpAndSettle();
    expect(find.text('Part starts at 1:15'), findsOneWidget);

    await tester.tap(find.text('Preview'));
    await tester.pump();
    expect(player.plays.single.asset, 'user:draft');
    expect(player.plays.single.from, const Duration(seconds: 75));
    expect(player.plays.single.to, const Duration(seconds: 105));
    player.finishClip();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save song'));
    await tester.pumpAndSettle();

    final saved = (await SoundRepository(db).all()).single;
    expect(saved.sound.title, 'Wake up');
    expect(saved.sound.source, SoundSource.user);
    expect(saved.sound.clipStart, const Duration(seconds: 75));
    expect(saved.audioPath, userAudioPath(saved.sound.id));
    expect(await UserSongRepository(db).bytes(saved.sound.id), [9, 9]);
    expect(find.text('30 s from 1:15'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Wake up'));
    await tester.pumpAndSettle();
    expect(await SoundRepository(db).all(), isEmpty);
  });

  testWidgets('says so when the file cannot be read', (tester) async {
    player.audioLength = null;
    await openLibrary(tester);

    await tester.tap(find.text('Add a song'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose a file'));
    await tester.pumpAndSettle();

    expect(find.textContaining('cannot be read'), findsOneWidget);
    expect(find.text('Save song'), findsNothing);
  });
}
