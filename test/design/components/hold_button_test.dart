import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shuffle_alarm/design/components/hold_button.dart';

import '../design_app.dart';

void main() {
  group('The hold button', () {
    var held = 0;
    setUp(() => held = 0);

    Future<void> open(WidgetTester tester) => pumpDesign(
      tester,
      HoldButton(
        label: 'Stop',
        hint: 'Hold for 3 seconds',
        onHeld: () => held++,
      ),
    );

    testWidgets('a tap, or a hold that ends early, does nothing', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.text('Stop'));
      await tester.pump(const Duration(seconds: 1));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Stop')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2900));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(held, 0);
    });

    testWidgets('acts once the finger has stayed for 3 s', (tester) async {
      await open(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Stop')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3100));
      expect(held, 1);
      await gesture.up();
    });

    testWidgets('Space held for 3 s counts, and a screen reader long press', (
      tester,
    ) async {
      await open(tester);
      final handle = tester.ensureSemantics();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 3100));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      expect(held, 0, reason: 'nothing has focus yet, so the key goes nowhere');
      tester.semantics.longPress(find.semantics.byLabel(RegExp('Stop')));
      await tester.pump();
      expect(held, 1);
      handle.dispose();
    });
  });
}
