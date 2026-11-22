import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shuffle_alarm/core/stop_place.dart';

void main() {
  test('every place is one of the six, and it is never the same twice', () {
    final random = Random(1);
    var previous = StopPlace.values.first;
    final seen = <StopPlace>{};
    for (var i = 0; i < 200; i++) {
      final next = nextStopPlace(previous, random);
      expect(next, isNot(previous));
      seen.add(next);
      previous = next;
    }
    expect(seen, StopPlace.values.toSet());
  });

  test('a place has a side and an order', () {
    expect(StopPlace.belowLeft.side, StopSide.left);
    expect(StopPlace.belowLeft.aboveSnooze, isFalse);
    expect(StopPlace.aboveRight.side, StopSide.right);
    expect(StopPlace.aboveRight.aboveSnooze, isTrue);
  });
}
