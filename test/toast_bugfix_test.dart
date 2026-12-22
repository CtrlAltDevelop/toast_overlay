import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

class _SlowStore implements ToastHistoryStore {
  _SlowStore(this.data);

  String? data;
  final gate = Completer<void>();

  @override
  Future<String?> read() async {
    final snapshot = data;
    await gate.future;
    return snapshot;
  }

  @override
  Future<void> write(String value) async => data = value;
}

void main() {
  testWidgets('the track result toast auto-dismisses', (tester) async {
    final c = await pumpApp(tester);
    final work = Completer<void>();
    unawaited(c.track(work.future, loading: 'Saving', success: 'Saved'));
    await tester.pumpAndSettle();
    work.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saved'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('adding a reference id stops the countdown', (tester) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg(title: 'Working'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    c.updateToast(
      id,
      const ToastConfig(
        status: ToastStatus.error,
        title: 'Failed',
        referenceId: 'abc',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
  });

  testWidgets('toasts keep working after the overlay is recreated', (
    tester,
  ) async {
    final overlayKey = GlobalKey<OverlayState>();
    Widget host(Key key) => MaterialApp(
      home: KeyedSubtree(
        key: key,
        child: Overlay(key: overlayKey, initialEntries: const []),
      ),
    );
    final c = ToastController(overlayResolver: () => overlayKey.currentState);
    await tester.pumpWidget(host(const ValueKey(1)));
    c.show(cfg(title: 'first', duration: null));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host(const ValueKey(2)));
    c.show(cfg(title: 'second', duration: null));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });

  test('a toast shown during restore does not overwrite history', () async {
    final seed = MemoryToastHistoryStore();
    final old = ToastHistory(store: seed)
      ..addRecord(
        ToastHistoryRecord(
          at: DateTime(2026),
          status: ToastStatus.info,
          title: 'old',
        ),
      );
    await old.flush();

    final store = _SlowStore(seed.data);
    final history = ToastHistory(store: store);
    final restoring = history.restore();
    history.addRecord(
      ToastHistoryRecord(
        at: DateTime(2026, 2),
        status: ToastStatus.info,
        title: 'new',
      ),
    );
    await Future<void>.delayed(Duration.zero);
    store.gate.complete();
    await restoring;
    await history.flush();

    final again = ToastHistory(store: MemoryToastHistoryStore(store.data));
    await again.restore();
    expect(again.records.map((r) => r.title), ['old', 'new']);
  });

  testWidgets('updated content is announced', (tester) async {
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
      SystemChannels.accessibility,
      (message) async {
        final map = message! as Map<Object?, Object?>;
        if (map['type'] == 'announce') {
          announced.add((map['data']! as Map)['message'] as String);
        }
        return null;
      },
    );
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final c = await pumpApp(tester);
    final id = c.show(cfg(title: 'Uploading', duration: null));
    await tester.pumpAndSettle();
    c.updateToast(id, cfg(title: 'Uploaded', duration: null));
    await tester.pumpAndSettle();
    expect(announced, ['Uploading', 'Uploaded']);
  });
}
