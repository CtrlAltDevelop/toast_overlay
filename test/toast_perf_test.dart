import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

void main() {
  testWidgets('updating a toast in place does not rebuild the stack', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg(title: 'Uploading', duration: null, progress: 0.1));
    await tester.pumpAndSettle();
    final builds = c.debugStackBuilds;

    expect(
      c.updateToast(
        id,
        cfg(title: 'Uploading 2', duration: null, progress: 0.5),
      ),
      isTrue,
    );
    await tester.pump();

    expect(c.debugStackBuilds, builds);
    expect(find.text('Uploading 2'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.5,
    );
  });

  testWidgets('changing position rebuilds the stack', (tester) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg(duration: null));
    await tester.pumpAndSettle();
    final builds = c.debugStackBuilds;
    c.updateToast(id, cfg(duration: null, position: ToastPosition.bottom));
    await tester.pump();
    expect(c.debugStackBuilds, greaterThan(builds));
  });

  testWidgets('slots are pooled and reused', (tester) async {
    final c = await pumpApp(tester);
    expect(c.debugPooledSlots, 0);
    c.show(cfg());
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(c.debugPooledSlots, 1);
    c.show(cfg());
    expect(c.debugPooledSlots, 0);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(c.debugPooledSlots, 1);
  });

  testWidgets('pool is bounded', (tester) async {
    final c = await pumpApp(tester, maxStack: 20);
    for (var i = 0; i < 20; i++) {
      c.show(cfg(title: 't$i'));
    }
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(c.debugPooledSlots, lessThanOrEqualTo(8));
  });
}
