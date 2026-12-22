import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

void main() {
  test(
    'there are six edge anchors plus center, and top/bottom stay the centres',
    () {
      expect(ToastPosition.values, hasLength(7));
      expect(ToastPosition.values.last, ToastPosition.center);
      expect(ToastPosition.topCenter, ToastPosition.top);
      expect(ToastPosition.bottomCenter, ToastPosition.bottom);
      expect(ToastPosition.topLeft.isTop, isTrue);
      expect(ToastPosition.bottomRight.isTop, isFalse);
      expect(ToastPosition.topLeft.shortName, 'topLeft');
    },
  );

  /// Left of the leading icon and right of the close button: the card body.
  Future<(double, double, double)> spanFor(
    WidgetTester tester,
    ToastPosition p,
  ) async {
    final controller = await pumpApp(tester);
    controller.show(cfg(position: p, duration: null));
    await tester.pump(const Duration(milliseconds: 400));
    return (
      tester.getTopLeft(find.byType(ToastLeadingIcon)).dx,
      tester.getTopRight(find.byType(ToastCloseButton)).dx,
      tester.getTopLeft(find.byType(ToastLeadingIcon)).dy,
    );
  }

  testWidgets('left positions hug the left edge', (tester) async {
    final (left, right, top) = await spanFor(tester, ToastPosition.topLeft);
    expect(left, lessThan(100));
    expect(right, lessThan(600));
    expect(top, lessThan(100));
  });

  testWidgets('right positions hug the right edge', (tester) async {
    final (left, right, top) = await spanFor(tester, ToastPosition.bottomRight);
    expect(right, greaterThan(740));
    expect(left, greaterThan(200));
    expect(top, greaterThan(400));
  });

  testWidgets('centre positions are centred', (tester) async {
    final (left, right, _) = await spanFor(tester, ToastPosition.bottom);
    expect((left + right) / 2, closeTo(400, 20));
  });

  testWidgets('toasts at different anchors coexist', (tester) async {
    final controller = await pumpApp(tester, maxStack: 3);
    controller.show(
      cfg(position: ToastPosition.topLeft, title: 'a', duration: null),
    );
    controller.show(
      cfg(position: ToastPosition.bottomRight, title: 'b', duration: null),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
  });
}
