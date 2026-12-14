import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

void main() {
  testWidgets('similar toasts collapse into one with a count', (tester) async {
    final c = await pumpApp(tester, maxStack: 3, groupSimilar: true);
    final a = c.show(cfg(title: 'Saved'));
    final b = c.show(cfg(title: 'Saved'));
    c.show(cfg(title: 'Saved'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(b, a);
    expect(c.visibleCount, 1);
    expect(find.textContaining('×3'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('different toasts are not grouped', (tester) async {
    final c = await pumpApp(tester, maxStack: 3, groupSimilar: true);
    c.show(cfg(title: 'Saved'));
    c.show(cfg(title: 'Deleted'));
    c.show(cfg(title: 'Saved', status: ToastStatus.error));
    await tester.pump();
    expect(c.visibleCount, 3);
    expect(find.textContaining('×'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('grouping is off by default', (tester) async {
    final c = await pumpApp(tester, maxStack: 3);
    c.show(cfg(title: 'Saved'));
    c.show(cfg(title: 'Saved'));
    await tester.pump();
    expect(c.visibleCount, 2);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('a repeat restarts the countdown', (tester) async {
    final c = await pumpApp(tester, groupSimilar: true);
    c.show(cfg(title: 'Saved'));
    await tester.pump(const Duration(seconds: 2));
    c.show(cfg(title: 'Saved'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.visibleCount, 1);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(c.visibleCount, 0);
  });

  test('count is part of ToastConfig equality and copyWith', () {
    final one = cfg();
    expect(one.count, 1);
    expect(one.copyWith(count: 2), isNot(one));
  });
}
