import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shuffle_alarm/core/stop_place.dart';
import 'package:shuffle_alarm/data/providers.dart';

/// Whether Stop sits in a different place at each ring (task 2.10): off until
/// the person turns it on, and also when the setting cannot be read.
final stopMovesProvider = NotifierProvider<StopMovesSetting, bool>(
  StopMovesSetting.new,
);

/// Reads and saves that choice. A ring never waits for it.
class StopMovesSetting extends Notifier<bool> {
  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  Future<void> _load() async {
    try {
      final on = await ref.read(settingsRepositoryProvider).stopMoves();
      if (ref.mounted) state = on;
    } on Object catch (error) {
      debugPrint('Could not read the Stop moves setting: $error');
    }
  }

  /// Turns it [on] or off. If that cannot be saved, the choice holds until
  /// the app closes.
  Future<void> turn({required bool on}) async {
    state = on;
    try {
      await ref.read(settingsRepositoryProvider).saveStopMoves(on: on);
    } on Object catch (error) {
      debugPrint('Could not save the Stop moves setting: $error');
    }
  }
}

/// Remembers where Stop was at the last ring, so the next one differs. Not
/// reactive: a ring page asks once, when it opens.
class StopPlaceKeeper {
  StopPlaceKeeper([Random? random]) : _random = random ?? Random();

  final Random _random;
  StopPlace _last = StopPlace.belowCenter;

  /// The place for a new ring.
  StopPlace next() => _last = nextStopPlace(_last, _random);
}

final stopPlaceKeeperProvider = Provider<StopPlaceKeeper>(
  (ref) => StopPlaceKeeper(),
);
