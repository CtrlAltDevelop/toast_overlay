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

  testWidgets('the countdown does not repaint the card', (tester) async {
    var paints = 0;
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        theme: ThemeData(
          extensions: [
            ToastTheme.light.copyWith(
              glowBuilder: (_, _) =>
                  CustomPaint(painter: _CountingPainter(() => paints++)),
            ),
          ],
        ),
        home: const SizedBox(),
      ),
    );
    ToastController(
      overlayResolver: () => key.currentState?.overlay,
    ).show(cfg(showTimeBar: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final settled = paints;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(paints, settled);
    await tester.pumpAndSettle();
  });

  testWidgets('dragging does not rebuild the card', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(title: 'drag', duration: null));
    await tester.pumpAndSettle();
    final before = tester.widget<ToastCard>(find.byType(ToastCard));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('drag')),
    );
    await gesture.moveBy(const Offset(0, -20));
    await gesture.moveBy(const Offset(0, -5));
    await tester.pump();
    expect(
      identical(tester.widget<ToastCard>(find.byType(ToastCard)), before),
      isTrue,
    );
    await gesture.up();
    await tester.pumpAndSettle();
  });

  test('a burst of toasts is saved once', () async {
    final store = _CountingStore();
    final history = ToastHistory(store: store);
    for (var i = 0; i < 5; i++) {
      history.addRecord(
        ToastHistoryRecord(
          at: DateTime(2026),
          status: ToastStatus.info,
          title: '$i',
        ),
      );
    }
    await history.flush();
    expect(store.writes, 1);
    expect(store.data, contains('"4"'));
  });
}

class _CountingPainter extends CustomPainter {
  _CountingPainter(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

class _CountingStore extends MemoryToastHistoryStore {
  int writes = 0;

  @override
  Future<void> write(String data) {
    writes++;
    return super.write(data);
  }
}
