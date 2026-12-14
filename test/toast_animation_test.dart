import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

class _Marker extends ToastAnimation {
  const _Marker();
  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  ) => KeyedSubtree(key: const Key('custom-anim'), child: child);
}

void main() {
  testWidgets('a custom animation is used', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(animation: const _Marker()));
    await tester.pump();
    expect(find.byKey(const Key('custom-anim')), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('scale animation scales the card', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(animation: ToastAnimation.scale));
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(ToastCard),
        matching: find.byType(ScaleTransition),
      ),
      findsWidgets,
    );
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('none shows the card fully opaque on the first frame', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    c.show(cfg(animation: ToastAnimation.none));
    await tester.pump();
    final fades = tester.widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(ToastCard),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fades.every((f) => f.opacity.value == 1), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('default slideFade starts transparent', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg());
    await tester.pump();
    final fade = tester.widget<FadeTransition>(
      find
          .descendant(
            of: find.byType(ToastCard),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, lessThan(0.5));
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  test('controller default animation applies when config uses the default', () {
    expect(cfg().animation, ToastAnimation.slideFade);
  });
}
