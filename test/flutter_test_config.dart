import 'dart:async';

import 'package:shuffle_alarm/design/components/record.dart';

/// Runs before the tests of every file: a record that plays does not turn, as
/// an endless turn would keep `pumpAndSettle` waiting. `record_test.dart`
/// switches it on.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Record.turns = false;
  await testMain();
}
