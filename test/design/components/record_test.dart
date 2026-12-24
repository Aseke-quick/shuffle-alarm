import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shuffle_alarm/design/components/record.dart';

import '../design_app.dart';

void main() {
  // The tests of the app keep the record still (test/flutter_test_config.dart).
  setUp(() => Record.turns = true);
  tearDown(() => Record.turns = false);

  double angle(WidgetTester tester) => tester
      .widget<RotationTransition>(
        find.descendant(
          of: find.byType(Record),
          matching: find.byType(RotationTransition),
        ),
      )
      .turns
      .value;

  Future<void> pump(WidgetTester tester, {required bool playing}) =>
      pumpDesign(tester, Center(child: Record(size: 200, playing: playing)));

  testWidgets('turns while a sound plays, and stops with it', (tester) async {
    await pump(tester, playing: true);
    await tester.pump(Record.turn ~/ 4);
    expect(angle(tester), closeTo(0.25, 0.01));

    await pump(tester, playing: false);
    await tester.pump(Record.turn ~/ 4);
    expect(angle(tester), closeTo(0.25, 0.01));
  });

  testWidgets('keeps still for someone who asks for less motion', (
    tester,
  ) async {
    askForLessMotion(tester);
    await pump(tester, playing: true);
    await tester.pump(Record.turn ~/ 4);

    expect(angle(tester), 0);
  });
}
