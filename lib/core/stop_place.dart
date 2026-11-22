import 'dart:math';

/// The side of the ringing page a Stop button sits on.
enum StopSide { left, center, right }

/// One of the fixed places of Stop on the ringing page when "Stop moves" is
/// on (task 2.10): a side, above or below Snooze. Never over the clock.
enum StopPlace {
  belowLeft(StopSide.left, aboveSnooze: false),
  belowCenter(StopSide.center, aboveSnooze: false),
  belowRight(StopSide.right, aboveSnooze: false),
  aboveLeft(StopSide.left, aboveSnooze: true),
  aboveCenter(StopSide.center, aboveSnooze: true),
  aboveRight(StopSide.right, aboveSnooze: true);

  StopPlace(this.side, {required this.aboveSnooze});

  final StopSide side;
  final bool aboveSnooze;
}

/// A place for the next ring, never the one of the [previous] ring.
StopPlace nextStopPlace(StopPlace previous, Random random) {
  final others = [
    for (final place in StopPlace.values)
      if (place != previous) place,
  ];
  return others[random.nextInt(others.length)];
}
