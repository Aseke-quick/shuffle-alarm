import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/database.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/data/user_song_repository.dart';
import 'package:shuffle_alarm/platform/providers.dart';

import '../../data/memory_database.dart';
import '../../platform/fake_platform.dart';
import '../alarms/alarms_app.dart';
import '../settings/reminder_app.dart';

void main() {
  late AppDatabase db;
  late FakeSoundPlayer player;
  late FakeVoiceRecorder recorder;

  setUp(() {
    useMemorySettings();
    db = memoryDatabase();
    player = FakeSoundPlayer()..audioLength = const Duration(seconds: 12);
    recorder = FakeVoiceRecorder();
  });

  Future<void> openRecorder(WidgetTester tester) async {
    await openAlarms(
      tester,
      db: db,
      now: wednesdayEvening,
      overrides: [
        soundPlayerProvider.overrideWithValue(player),
        voiceRecorderProvider.overrideWithValue(recorder),
      ],
    );
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Record a voice message'));
    await tester.pumpAndSettle();
  }

  testWidgets('records, names, previews, saves and deletes a message', (
    tester,
  ) async {
    await openRecorder(tester);
    expect(find.textContaining('never uploaded'), findsOneWidget);
    expect(recorder.starts, 0, reason: 'the microphone is asked for later');

    await tester.tap(find.text('Record'));
    await tester.pump();
    expect(recorder.starts, 1);
    expect(find.textContaining('Recording'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(player.addedAudio, ['user:voice-draft']);
    expect(find.text('Save message'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Mom');
    await tester.pump();
    await tester.tap(find.text('Preview'));
    await tester.pump();
    expect(player.plays.single.asset, 'user:voice-draft');
    expect(player.plays.single.to, const Duration(seconds: 12));
    player.finishClip();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save message'));
    await tester.pumpAndSettle();

    final saved = (await SoundRepository(db).all()).single;
    expect(saved.sound.title, 'Mom');
    expect(saved.sound.source, SoundSource.voice);
    expect(saved.audioPath, userAudioPath(saved.sound.id));
    expect(await UserSongRepository(db).bytes(saved.sound.id), [7, 7, 7]);
    expect(find.text('12 s'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete Mom'));
    await tester.pumpAndSettle();
    expect(await SoundRepository(db).all(), isEmpty);
  });

  testWidgets('closes without a message, and leaves the player alone', (
    tester,
  ) async {
    await openRecorder(tester);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Record'), findsNothing);
    expect(tester.takeException(), isNull);
    expect(player.stopCalls, 0);
    expect(recorder.starts, 0);
  });

  testWidgets('says so when the microphone is not allowed', (tester) async {
    recorder.allowed = false;
    await openRecorder(tester);
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(find.textContaining('microphone is not available'), findsOneWidget);
    expect(find.text('Save message'), findsNothing);
  });
}
