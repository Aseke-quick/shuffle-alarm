import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/models/clock_time.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/core/ring_mix.dart';
import 'package:shuffle_alarm/data/alarm_repository.dart';
import 'package:shuffle_alarm/data/providers.dart';
import 'package:shuffle_alarm/data/sound_repository.dart';
import 'package:shuffle_alarm/features/alarms/tonight_mix.dart';
import 'package:shuffle_alarm/features/ringing/ring_mixes.dart';
import 'package:shuffle_alarm/platform/providers.dart';

import '../../data/memory_database.dart';
import '../../platform/fake_platform.dart';

void main() {
  test("gives the platform Tonight's mix and more for the alarms that are on, "
      'again after a change', () async {
    final (container, scheduler) = await _open(ringsAlone: true);
    await pumpEventQueue(times: 200);

    expect(scheduler.mixes.keys, unorderedEquals(['daily', 'once']));
    expect(scheduler.mixes['daily'], hasLength(mixesAhead));
    expect(scheduler.mixes['once'], hasLength(1));
    expect(scheduler.texts?.stop, 'Stop');
    final mix = (await container.read(tonightMixProvider.future))!;
    expect([
      for (final clip in scheduler.mixes[mix.alarm.id]!.first) clip.soundId,
    ], mix.plan.soundIds);
    expect(
      (container.read(soundPlayerProvider) as FakeSoundPlayer).preloaded,
      contains('user:song'),
    );

    final skipped = mix.plan.soundIds.first;
    await container.read(tonightMixProvider.notifier).skip(skipped);
    await pumpEventQueue(times: 200);
    expect([
      for (final clip in scheduler.mixes[mix.alarm.id]!.first) clip.soundId,
    ], isNot(contains(skipped)));
  });

  test('does nothing on a platform where the app rings', () async {
    final (_, scheduler) = await _open(ringsAlone: false);
    await pumpEventQueue(times: 200);

    expect(scheduler.texts, isNull);
  });
}

Future<(ProviderContainer, FakeAlarmScheduler)> _open({
  required bool ringsAlone,
}) async {
  final db = memoryDatabase();
  addTearDown(db.close);
  for (final id in ['a', 'b', 'song']) {
    await SoundRepository(db).save(
      StoredSound(
        Sound(
          id: id,
          title: id,
          source: SoundSource.builtin,
          genre: 'pop',
          intensity: 1,
          duration: const Duration(seconds: 20),
        ),
        audioPath: id == 'song' ? 'user:song' : 'assets/$id.wav',
      ),
    );
  }
  for (final (id, days, enabled) in [
    ('daily', {1, 2, 3, 4, 5, 6, 7}, true),
    ('once', <int>{}, true),
    ('off', <int>{}, false),
  ]) {
    await AlarmRepository(db).save(
      Alarm(
        id: id,
        time: ClockTime(hour: id == 'once' ? 9 : 7, minute: 0),
        repeatDays: days,
        enabled: enabled,
      ),
    );
  }
  final scheduler = FakeAlarmScheduler(ringsAlone: ringsAlone);
  final container = ProviderContainer.test(
    overrides: [
      databaseProvider.overrideWithValue(db),
      alarmSchedulerProvider.overrideWithValue(scheduler),
      soundPlayerProvider.overrideWithValue(FakeSoundPlayer()),
    ],
  )..listen(ringMixesProvider, (_, _) {});
  return (container, scheduler);
}
