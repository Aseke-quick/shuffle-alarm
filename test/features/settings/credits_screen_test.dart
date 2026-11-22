import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/data/library_manifest.dart';
import 'package:shuffle_alarm/features/settings/credits_screen.dart';

import '../../data/memory_database.dart';
import '../../platform/fake_platform.dart';
import 'reminder_app.dart';

LibraryEntry _entry(String id, String license, String attribution) =>
    LibraryEntry(
      id: id,
      title: id,
      artist: 'A',
      genre: 'pop',
      intensity: 1,
      file: 'pop/$id.mp3',
      duration: const Duration(seconds: 20),
      license: license,
      sourceUrl: 'https://example.com/$id',
      attribution: attribution,
    );

void main() {
  setUp(useMemorySettings);

  Future<void> openCredits(
    WidgetTester tester,
    List<LibraryEntry> entries,
  ) async {
    await openWithReminder(
      tester,
      db: memoryDatabase(),
      notifications: FakeSystemNotifications(),
      now: DateTime(2026, 11, 11, 20),
      overrides: [
        libraryEntriesProvider.overrideWithValue(() async => entries),
      ],
    );
    await openSettings(tester);
    await tester.tap(find.text('Credits'));
    await tester.pumpAndSettle();
  }

  testWidgets('opens from Settings and lists every attribution', (
    tester,
  ) async {
    await openCredits(tester, [
      _entry('dawn', 'CC BY 4.0', '"Dawn" by Ann, CC BY 4.0'),
      _entry('tape', 'original', '"Tape" by Wakemix, an original.'),
    ]);

    expect(find.text('Music and sounds by others'), findsOneWidget);
    expect(find.text('"Dawn" by Ann, CC BY 4.0'), findsOneWidget);
    expect(find.text('CC BY 4.0 · https://example.com/dawn'), findsOneWidget);
    expect(find.text('Made for Wakemix'), findsOneWidget);
    expect(find.text('"Tape" by Wakemix, an original.'), findsOneWidget);
  });

  testWidgets('says so when nothing is bundled', (tester) async {
    await openCredits(tester, const []);
    expect(find.text('No sounds to credit yet.'), findsOneWidget);
  });
}
