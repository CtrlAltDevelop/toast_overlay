import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

Future<ToastController> _fill(WidgetTester tester, int count) async {
  final c = await pumpApp(tester, maxStack: 6, collapseAfter: 2);
  for (var i = 1; i <= count; i++) {
    c.show(cfg(title: 'T$i', duration: null));
  }
  await tester.pump(const Duration(milliseconds: 400));
  return c;
}

void main() {
  testWidgets('shows the newest toasts and a +N more chip', (tester) async {
    final c = await _fill(tester, 4);
    expect(c.visibleCount, 4);
    expect(find.text('T4'), findsOneWidget);
    expect(find.text('T3'), findsOneWidget);
    expect(find.text('T2'), findsNothing);
    expect(find.text('T1'), findsNothing);
    expect(find.text('+2 more'), findsOneWidget);
  });

  testWidgets('tapping the chip expands the whole stack', (tester) async {
    await _fill(tester, 4);
    await tester.tap(find.text('+2 more'));
    await tester.pump(const Duration(milliseconds: 400));
    for (final t in ['T1', 'T2', 'T3', 'T4']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.textContaining('more'), findsNothing);
  });

  testWidgets('no chip while the stack fits', (tester) async {
    await _fill(tester, 2);
    expect(find.textContaining('more'), findsNothing);
  });

  testWidgets('the label comes from ToastStrings', (tester) async {
    final c = await _fill(tester, 3);
    expect(
      const ToastStrings(moreToasts: '{count} weitere').moreLabel(5),
      '5 weitere',
    );
    expect(c.collapseAfter, 2);
  });
}
