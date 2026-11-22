import 'package:flutter_test/flutter_test.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/data/database.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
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
    player = FakeSoundPlayer(needsUnlock: false);
  });

  Future<void> save(String id, String genre, int intensity) =>
      SoundRepository(db).save(
        StoredSound(
          Sound(
            id: id,
            title: id,
            source: SoundSource.builtin,
            genre: genre,
            intensity: intensity,
            duration: const Duration(seconds: 20),
          ),
          audioPath: 'assets/library/$genre/$id.wav',
        ),
      );

  testWidgets('browse by genre in library order, and preview a clip', (
    tester,
  ) async {
    await save('strong-beat', 'lo-fi', 3);
    await save('soft-tape', 'lo-fi', 1);
    await save('sunny', 'pop', 2);
    await openAlarms(
      tester,
      db: db,
      now: wednesdayEvening,
      overrides: [soundPlayerProvider.overrideWithValue(player)],
    );
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    expect(find.text('Sound library'), findsOneWidget);
    final pop = tester.getTopLeft(find.text('Pop')).dy;
    final lofi = tester.getTopLeft(find.text('Lo-fi')).dy;
    expect(pop, lessThan(lofi), reason: 'pop comes before lo-fi');

    await tester.tap(find.text('Lo-fi'));
    await tester.pumpAndSettle();
    final soft = tester.getTopLeft(find.text('soft-tape')).dy;
    final strong = tester.getTopLeft(find.text('strong-beat')).dy;
    expect(soft, lessThan(strong), reason: 'gentle first');

    await tester.tap(find.byTooltip('Preview soft-tape'));
    await tester.pump();
    expect(player.plays.single.asset, 'assets/library/lo-fi/soft-tape.wav');
  });
}
