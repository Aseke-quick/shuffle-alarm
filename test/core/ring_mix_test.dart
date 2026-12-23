import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:shuffle_alarm/core/adaptive_weights.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/models/clock_time.dart';
import 'package:shuffle_alarm/core/models/ring_event.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/core/ring_mix.dart';
import 'package:shuffle_alarm/core/ring_plan.dart';
import 'package:shuffle_alarm/core/ring_sequence.dart';

void main() {
  final weights = const SoundWeights.start()
      .afterSnooze('sound-1')
      .afterStop('sound-2');

  test('the clips of a mix say which part of which file plays, how loud', () {
    final clips = buildRingSequence(_alarm(), _pool, weights, 1);
    final mix = mixOf(clips, {'sound-1': 'one.wav'});

    expect(mix, hasLength(clips.length));
    for (final (i, clip) in clips.indexed) {
      expect(mix[i].soundId, clip.sound.id);
      expect(mix[i].from, clip.window.start);
      expect(mix[i].to, clip.window.end);
      expect(mix[i].volume, clip.volume);
      expect(mix[i].audioPath, clip.sound.id == 'sound-1' ? 'one.wav' : '');
    }
  });

  test('a repeating alarm gets a mix for each of its next mornings, the plan '
      'first, and a one-time alarm gets one', () {
    final daily = _alarm(days: {1, 2, 3, 4, 5, 6, 7});
    final plan = buildRingPlan(
      daily,
      DateTime(2026, 11, 11, 7),
      _pool,
      weights,
      5,
    ).skipping('sound-3');

    final rings = ringsAhead(daily, _pool, weights, Random(1), plan: plan);
    expect(rings, hasLength(mixesAhead));
    expect(rings.first, clipsOfPlan(plan, daily, _pool, weights));
    expect(_ids(rings.first), isNot(contains('sound-3')));
    expect({for (final ring in rings) _ids(ring).join()}, hasLength(7));

    expect(ringsAhead(daily, _pool, weights, Random(1)), hasLength(mixesAhead));
    expect(ringsAhead(_alarm(), _pool, weights, Random(1)), hasLength(1));
    expect(ringsAhead(_alarm(), _pool, weights, Random(1), plan: plan), [
      clipsOfPlan(plan, _alarm(), _pool, weights),
    ]);
  });

  test('the order that the platform plays gives the same clips again', () {
    for (var seed = 0; seed < 200; seed++) {
      final alarm = _alarm(gentleStart: seed.isEven);
      final snoozed = seed % 3 == 0 ? 'sound-${1 + seed % 8}' : null;
      final ring = buildRingSequence(
        alarm,
        _pool,
        weights,
        seed,
        snoozedSoundId: snoozed,
        skipped: seed % 5 == 0 ? {'sound-4', 'sound-5'} : const {},
      );

      expect(
        clipsOfRing(
          _ids(ring),
          alarm,
          _pool,
          // They have learned since.
          const SoundWeights.start(),
          snoozedSoundId: snoozed,
        ),
        ring,
        reason: 'Seed $seed',
      );
    }
  });

  group('eventsUntil', () {
    final start = DateTime(2026, 11, 11, 7);
    final clips = buildRingSequence(_alarm(), _pool, weights, 1);

    test('has each clip that played, and the tap in the last', () {
      final end = start.add(clips[2].startsAt).add(const Duration(seconds: 3));
      final events = eventsUntil(
        clips,
        startsAt: start,
        end: end,
        action: RingAction.stop,
      );

      expect(events, [
        for (final clip in clips.take(2))
          RingEvent(
            soundId: clip.sound.id,
            startedAt: start.add(clip.startsAt),
            endedAt: start.add(clip.endsAt),
            action: RingAction.timeout,
          ),
        RingEvent(
          soundId: clips[2].sound.id,
          startedAt: start.add(clips[2].startsAt),
          endedAt: end,
          action: RingAction.stop,
        ),
      ]);
    });

    test('has the tap also at the edges of the ring', () {
      for (final end in [
        start.subtract(const Duration(seconds: 1)),
        start,
        start.add(clips.last.endsAt),
        start.add(const Duration(hours: 1)),
      ]) {
        final events = eventsUntil(
          clips,
          startsAt: start,
          end: end,
          action: RingAction.stop,
        );
        expect(events.last.action, RingAction.stop, reason: '$end');
        expect(
          events.where((event) => event.action == RingAction.stop),
          hasLength(1),
        );
        expect(events.last.endedAt.isBefore(events.last.startedAt), isFalse);
      }
    });
  });
}

List<String> _ids(List<RingClip> clips) => [
  for (final clip in clips) clip.sound.id,
];

Alarm _alarm({Set<int> days = const {}, bool gentleStart = true}) => Alarm(
  id: 'alarm',
  time: ClockTime(hour: 7, minute: 0),
  repeatDays: days,
  gentleStart: gentleStart,
);

final List<Sound> _pool = [
  for (var i = 1; i <= 8; i++)
    Sound(
      id: 'sound-$i',
      title: 'Sound $i',
      source: SoundSource.builtin,
      genre: 'pop',
      intensity: 1 + i % 3,
      duration: Duration(seconds: 15 + i),
    ),
];
