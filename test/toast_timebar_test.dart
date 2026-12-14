import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

void main() {
  testWidgets('time bar is off by default', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg());
    await tester.pump();
    expect(find.byType(ToastTimeBar), findsNothing);
  });

  testWidgets('time bar drains as the countdown runs', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(showTimeBar: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    final box = tester.widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(ToastTimeBar),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(box.widthFactor, closeTo(0.5, 0.05));
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('no time bar without an auto-dismiss duration', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(showTimeBar: true, duration: null));
    await tester.pump();
    expect(find.byType(ToastTimeBar), findsNothing);
  });

  testWidgets('showToast forwards showTimeBar', (tester) async {
    final c = await pumpApp(tester);
    c.showToast(status: ToastStatus.info, title: 'x', showTimeBar: true);
    await tester.pump();
    expect(find.byType(ToastTimeBar), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });
}
