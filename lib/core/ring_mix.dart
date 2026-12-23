import 'dart:math';

import 'package:meta/meta.dart';

import 'package:shuffle_alarm/core/adaptive_weights.dart';
import 'package:shuffle_alarm/core/models/alarm.dart';
import 'package:shuffle_alarm/core/models/ring_event.dart';
import 'package:shuffle_alarm/core/models/sound.dart';
import 'package:shuffle_alarm/core/ring_plan.dart';
import 'package:shuffle_alarm/core/ring_sequence.dart';

/// A clip of a ring that the platform plays without the app: everything a
/// player needs. The clips of a mix follow each other without a gap.
@immutable
class MixClip {
  const MixClip({
    required this.soundId,
    required this.audioPath,
    required this.from,
    required this.to,
    required this.volume,
  });

  final String soundId;

  /// Where its audio is: an asset path, or `user:<id>`.
  final String audioPath;

  /// The part of the file that plays.
  final Duration from;
  final Duration to;

  /// From 0 to 1.
  final double volume;

  @override
  bool operator ==(Object other) =>
      other is MixClip &&
      other.soundId == soundId &&
      other.audioPath == audioPath &&
      other.from == from &&
      other.to == to &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(soundId, audioPath, from, to, volume);

  @override
  String toString() => 'MixClip($soundId, $from to $to, volume: $volume)';
}

/// How many mixes a repeating alarm gets ahead. It plays them in turn, so the
/// mornings differ also when nobody opens the app.
const mixesAhead = 7;

/// [clips] for a platform that plays them on its own. [audioPaths] has the
/// audio of each sound, by its id. A sound without one has an empty path, and
/// the platform plays its tone.
List<MixClip> mixOf(List<RingClip> clips, Map<String, String> audioPaths) => [
  for (final clip in clips)
    MixClip(
      soundId: clip.sound.id,
      audioPath: audioPaths[clip.sound.id] ?? '',
      from: clip.window.start,
      to: clip.window.end,
      volume: clip.volume,
    ),
];

/// The next rings of [alarm], for a platform that rings without the app: first
/// the ring of its stored [plan], if it has one, then new ones. A one-time
/// alarm rings once.
List<List<RingClip>> ringsAhead(
  Alarm alarm,
  Iterable<Sound> pool,
  SoundWeights weights,
  Random random, {
  RingPlan? plan,
}) => [
  if (plan != null) clipsOfPlan(plan, alarm, pool, weights),
  for (
    var i = plan == null ? 0 : 1;
    i < (alarm.repeatDays.isEmpty ? 1 : mixesAhead);
    i++
  )
    buildRingSequence(alarm, pool, weights, newRingSeed(random)),
];

/// The clips of the ring that the platform plays on its own, in the order of
/// [soundIds]. With the sounds of that ring it is that ring exactly, and it
/// plays no other sound of [pool].
List<RingClip> clipsOfRing(
  List<String> soundIds,
  Alarm alarm,
  Iterable<Sound> pool,
  SoundWeights weights, {
  String? snoozedSoundId,
}) => buildRingSequence(
  alarm,
  pool,
  weights,
  0,
  snoozedSoundId: snoozedSoundId,
  planned: soundIds,
  skipped: {
    for (final sound in pool)
      if (!soundIds.contains(sound.id)) sound.id,
  },
);

/// What a ring of [clips] that started at [startsAt] and ended with [action]
/// at [end] played, for the log: nobody wrote it while it rang.
List<RingEvent> eventsUntil(
  List<RingClip> clips, {
  required DateTime startsAt,
  required DateTime end,
  required RingAction action,
}) {
  final events = <RingEvent>[];
  for (final clip in clips) {
    final from = startsAt.add(clip.startsAt);
    final to = startsAt.add(clip.endsAt);
    final last = !to.isBefore(end) || identical(clip, clips.last);
    events.add(
      RingEvent(
        soundId: clip.sound.id,
        startedAt: from,
        endedAt: !last
            ? to
            : end.isBefore(from)
            ? from
            : end,
        action: last ? action : RingAction.timeout,
      ),
    );
    if (last) break;
  }
  return events;
}
