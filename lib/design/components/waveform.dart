import 'dart:math' as math;

/// The heights of [count] bars for [seed], from 0.2 to 1 of the full
/// height, lower at the ends: a small waveform as decoration, the same for
/// the same seed, such as the id of a sound.
///
/// The same on every platform and in every run: Dart's `String.hashCode`
/// and `Random` can differ between the web and the Dart VM, so this has a
/// hash and a random number generator of its own. Every product stays
/// below 2^53, so JavaScript computes them exactly too.
List<double> waveformHeights(String seed, int count) {
  const modulus = 2147483647; // 2^31 - 1
  var state = 1;
  for (final unit in seed.codeUnits) {
    state = (state * 31 + unit) % modulus;
  }
  // The minimal standard generator of Park and Miller, which needs a state
  // from 1 to modulus - 1.
  if (state == 0) state = 1;
  double next() {
    state = state * 48271 % modulus;
    return state / modulus;
  }

  final heights = <double>[];
  var previous = next();
  for (var i = 0; i < count; i++) {
    final value = next();
    // Each bar leans on the one before, like a sound that rises and falls.
    final level = 0.6 * value + 0.4 * previous;
    previous = value;
    final envelope = math.sin(math.pi * (i + 0.5) / count);
    heights.add(0.2 + 0.8 * level * (0.45 + 0.55 * envelope));
  }
  return heights;
}
