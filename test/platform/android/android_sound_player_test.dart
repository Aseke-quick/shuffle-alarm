import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/platform/android/android_sound_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('wakemix/sound');
  final calls = <MethodCall>[];
  final copies = <String>{};
  late AndroidSoundPlayer player;
  setUp(() {
    calls.clear();
    copies.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'missingAudio':
              return [
                for (final path in call.arguments as List<Object?>)
                  if (!copies.contains(path)) path,
              ];
            case 'addAudio':
              final path =
                  (call.arguments as Map<Object?, Object?>)['path']! as String;
              copies.add(path);
              return path == 'user:bad' ? null : 1500;
          }
          return null;
        });
    player = AndroidSoundPlayer()
      ..useUserAudio((path) async => path == 'user:gone' ? null : Uint8List(1));
  });

  test('plays a sound of the app at once', () async {
    await player.play(
      'assets/a.wav',
      from: const Duration(seconds: 1),
      to: const Duration(seconds: 3),
      volume: 0.7,
    );

    expect(calls.single.method, 'play');
    expect(calls.single.arguments, {
      'path': 'assets/a.wav',
      'from': 1000,
      'to': 3000,
      'volume': 0.7,
    });
  });

  test("copies a person's own sound out of the database once", () async {
    for (var i = 0; i < 2; i++) {
      await player.play(
        'user:song',
        from: Duration.zero,
        to: const Duration(seconds: 3),
        volume: 1,
      );
    }
    await player.preload(['assets/a.wav', 'user:gone', 'user:song']);

    expect(calls.where((call) => call.method == 'addAudio'), hasLength(1));
    expect(copies, {'user:song'});
  });

  test('says how long a file is, or null when it cannot be read', () async {
    expect(
      await player.addAudio('user:a', Uint8List(1)),
      const Duration(milliseconds: 1500),
    );
    expect(await player.addAudio('user:bad', Uint8List(1)), isNull);
  });
}
