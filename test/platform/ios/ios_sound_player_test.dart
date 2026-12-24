import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/platform/ios/ios_sound_player.dart';
import 'package:shuffle_alarm/platform/sound_player.dart';

void main() {
  const channel = MethodChannel('wakemix/alarms');
  const length = Duration(seconds: 20);

  void phone(WidgetTester tester, {required bool rings}) => tester
      .binding
      .defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async => rings);

  testWidgets('follows a clip of a ring to its end or its stop', (
    tester,
  ) async {
    phone(tester, rings: true);
    final player = IosSoundPlayer();
    var ended = 0;
    Future<void> play() => player
        .play('a.wav', from: Duration.zero, to: length, volume: 1)
        .then((_) => ended++);

    final first = play();
    await tester.pump(const Duration(seconds: 19));
    expect(ended, 0);
    await tester.pump(const Duration(seconds: 2));
    await first;
    expect(ended, 1);

    final second = play();
    await tester.pump(const Duration(seconds: 1));
    await player.stop();
    await second;
    expect(ended, 2);
  });

  testWidgets('plays nothing outside a ring', (tester) async {
    phone(tester, rings: false);
    await expectLater(
      IosSoundPlayer().playTone(length: length, volume: 1),
      throwsA(isA<SoundBlockedException>()),
    );
  });
}
