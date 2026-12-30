import 'dart:async';
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

Future<(ToastController, GlobalKey<NavigatorState>)> _queueApp(
  WidgetTester tester, {
  int maxStack = 1,
  bool groupSimilar = false,
  List<NavigatorObserver> observers = const [],
}) async {
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: key,
      navigatorObservers: observers,
      home: const Scaffold(body: SizedBox.expand()),
    ),
  );
  final controller = ToastController(
    overlayResolver: () => key.currentState?.overlay,
    maxStack: maxStack,
    groupSimilar: groupSimilar,
    overflow: ToastOverflow.queue,
  );
  return (controller, key);
}

void main() {
  testWidgets('a queued toast appears when room is made', (tester) async {
    final (c, _) = await _queueApp(tester);
    c.show(cfg(title: 'first'));
    final second = c.show(cfg(title: 'second', duration: null));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('second'), findsNothing);
    expect(c.queuedCount, 1);
    expect(c.toastCount.value, 1);

    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(find.text('first'), findsNothing);
    expect(find.text('second'), findsOneWidget);
    expect(c.queuedCount, 0);
    c.dismissToast(second);
    await tester.pumpAndSettle();
    expect(c.toastCount.value, 0);
  });

  testWidgets('queued toasts can be updated, dropped and cleared', (
    tester,
  ) async {
    final (c, _) = await _queueApp(tester);
    final reasons = <ToastDismissReason>[];
    final first = c.show(cfg(title: 'first', duration: null));
    final second = c.show(cfg(title: 'second'));
    c.show(cfg(title: 'third').copyWith(onDismissed: reasons.add));
    expect(c.updateToast(second, cfg(title: 'second v2')), isTrue);
    c.dismissToast(second);
    expect(c.queuedCount, 1);
    c.clearQueue();
    expect(c.queuedCount, 0);
    expect(reasons, [ToastDismissReason.programmatic]);
    c.show(cfg(title: 'fourth'));
    c.dismissAll();
    await tester.pumpAndSettle();
    expect(find.text('fourth'), findsNothing);
    expect(c.isShowing, isFalse);
    expect(await c.closed(first), isNull);
  });

  testWidgets('similar toasts fold together while queued', (tester) async {
    final (c, _) = await _queueApp(tester, groupSimilar: true);
    c.show(cfg(title: 'first', duration: null));
    final a = c.show(cfg(title: 'same', duration: null));
    expect(c.show(cfg(title: 'same', duration: null)), a);
    expect(c.queuedCount, 1);
    c.dismiss();
    await tester.pumpAndSettle();
  });

  testWidgets('a dedupeKey replaces in place and restarts the countdown', (
    tester,
  ) async {
    final c = await pumpApp(tester, maxStack: 3);
    ToastConfig sync(String title) =>
        cfg(title: title).copyWith(dedupeKey: 'sync');
    final id = c.show(sync('Syncing'));
    await tester.pump(const Duration(seconds: 2));
    expect(c.show(sync('Synced')), id);
    await tester.pump();
    expect(find.text('Syncing'), findsNothing);
    expect(c.visibleCount, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Synced'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(c.isShowing, isFalse);
  });

  testWidgets('a dedupeKey revives a leaving toast', (tester) async {
    final c = await pumpApp(tester);
    final keyed = cfg(duration: null).copyWith(dedupeKey: 1);
    final id = c.show(keyed);
    await tester.pumpAndSettle();
    c.dismissToast(id);
    await tester.pump(const Duration(milliseconds: 100));
    c.show(keyed);
    await tester.pumpAndSettle();
    expect(find.text('Hi'), findsOneWidget);
    c.dismiss();
  });

  testWidgets('closed completes with the reason', (tester) async {
    final c = await pumpApp(tester);
    ToastDismissReason? reason;
    c.closed(c.show(cfg())).then((r) => reason = r);
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(reason, ToastDismissReason.timeout);
  });

  testWidgets('pause and resume hold the countdown', (tester) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg());
    await tester.pump();
    expect(c.pause(id), isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Hi'), findsOneWidget);
    expect(c.resume(id), isTrue);
    expect(c.resume(id), isFalse);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(find.text('Hi'), findsNothing);
    expect(c.pause(id), isFalse);
  });

  testWidgets('pauseAll and resumeAll', (tester) async {
    final c = await pumpApp(tester, maxStack: 2);
    c.show(cfg(title: 'a'));
    c.show(cfg(title: 'b'));
    c.pauseAll();
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(c.visibleCount, 2);
    c.resumeAll();
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(c.visibleCount, 0);
  });

  testWidgets('restartCountdown starts over', (tester) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg());
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(c.restartCountdown(id), isTrue);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Hi'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(c.restartCountdown(id), isFalse);
  });

  testWidgets('dismissWhere removes only what matches', (tester) async {
    final c = await pumpApp(tester, maxStack: 3);
    c.show(cfg(title: 'ok', duration: null));
    c.show(cfg(title: 'bad', status: ToastStatus.error, duration: null));
    await tester.pumpAndSettle();
    expect(c.dismissWhere((t) => t.status == ToastStatus.error), 1);
    await tester.pumpAndSettle();
    expect(find.text('ok'), findsOneWidget);
    expect(find.text('bad'), findsNothing);
    c.dismiss();
  });

  testWidgets('dismissAll removes collapsed toasts too', (tester) async {
    final c = await pumpApp(tester, maxStack: 4, collapseAfter: 1);
    var dismissed = 0;
    for (var i = 0; i < 4; i++) {
      c.show(
        cfg(
          title: 't$i',
          duration: null,
        ).copyWith(onDismissed: (_) => dismissed++),
      );
    }
    await tester.pumpAndSettle();
    c.dismissAll();
    expect(dismissed, 3);
    await tester.pumpAndSettle();
    expect(dismissed, 4);
    expect(c.isShowing, isFalse);
  });

  testWidgets('hiding the close button, and its semantics dismiss', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = await pumpApp(tester);
    c.show(cfg(duration: null).copyWith(showCloseButton: false));
    await tester.pumpAndSettle();
    expect(find.byType(ToastCloseButton), findsNothing);
    final node = tester.getSemantics(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.onDismiss != null,
      ),
    );
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.dismiss,
        viewId: tester.view.viewId,
        nodeId: node.id,
      ),
    );
    await tester.pumpAndSettle();
    expect(c.isShowing, isFalse);
    handle.dispose();
  });

  testWidgets('line limits and side margin', (tester) async {
    final c = await pumpApp(tester);
    c.show(
      cfg(duration: null).copyWith(
        subtitle: 'sub',
        titleMaxLines: 4,
        subtitleMaxLines: 6,
        horizontalMargin: 0,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('Hi')).maxLines, 4);
    expect(tester.widget<Text>(find.text('sub')).maxLines, 6);
    expect(
      tester.widget<ToastCard>(find.byType(ToastCard)).margin,
      EdgeInsets.zero,
    );
    c.dismiss();
  });

  testWidgets('announcement replaces what a screen reader hears', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final c = await pumpApp(tester);
    c.show(cfg(duration: null).copyWith(announcement: 'Upload finished'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Upload finished'), findsOneWidget);
    expect(find.bySemanticsLabel('Hi'), findsNothing);
    c.dismiss();
    handle.dispose();
  });

  testWidgets('persistForScreenReaders keeps the toast up', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final c = await pumpApp(tester);
    c.show(cfg().copyWith(persistForScreenReaders: true));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('Hi'), findsOneWidget);
    c.dismiss();
  });

  testWidgets('dismissOnTapOutside', (tester) async {
    final c = await pumpApp(tester);
    c.show(cfg(duration: null).copyWith(dismissOnTapOutside: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hi'));
    await tester.pumpAndSettle();
    expect(c.isShowing, isTrue);
    await tester.tapAt(const Offset(400, 500));
    await tester.pumpAndSettle();
    expect(c.isShowing, isFalse);
  });

  testWidgets('the navigator observer dismisses on a page change only', (
    tester,
  ) async {
    ToastController? controller;
    final key = GlobalKey<NavigatorState>();
    final observer = _Lazy(() => controller!);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        navigatorObservers: [observer],
        home: const Scaffold(),
      ),
    );
    final c = controller = ToastController(
      overlayResolver: () => key.currentState?.overlay,
    );
    c.show(cfg(duration: null));
    await tester.pumpAndSettle();

    unawaited(
      showDialog<void>(
        context: key.currentContext!,
        builder: (_) => const Text('dialog'),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.isShowing, isTrue);
    key.currentState!.pop();
    await tester.pumpAndSettle();

    unawaited(
      key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Scaffold()),
      ),
    );
    await tester.pumpAndSettle();
    expect(c.isShowing, isFalse);
  });

  testWidgets('track is not folded into a grouped card', (tester) async {
    final c = await pumpApp(tester, maxStack: 3, groupSimilar: true);
    final a = Completer<void>();
    final b = Completer<void>();
    c.track(a.future, loading: 'Saving', success: 'Saved a');
    c.track(b.future, loading: 'Saving', success: 'Saved b');
    await tester.pump();
    expect(c.visibleCount, 2);
    a.complete();
    b.complete();
    await tester.pump();
    expect(find.text('Saved a'), findsOneWidget);
    expect(find.text('Saved b'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('updateToast that moves a toast also redraws it', (tester) async {
    final c = await pumpApp(tester);
    final id = c.show(cfg(title: 'old', duration: null));
    await tester.pumpAndSettle();
    c.updateToast(
      id,
      cfg(title: 'new', duration: null, position: ToastPosition.bottom),
    );
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);
    expect(tester.getCenter(find.text('new')).dy, greaterThan(300));
    c.dismiss();
  });

  testWidgets('disabled animations do not shorten the countdown', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final c = await pumpApp(tester);
    c.show(cfg());
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Hi'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(c.isShowing, isFalse);
  });

  testWidgets('a bottom toast clears the keyboard', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    final c = await pumpApp(tester);
    c.show(cfg(position: ToastPosition.bottom, duration: null));
    await tester.pumpAndSettle();
    final keyboardTop = 600 - 900 / tester.view.devicePixelRatio;
    expect(
      tester.getBottomLeft(find.byType(ToastCard)).dy,
      lessThanOrEqualTo(keyboardTop),
    );
    c.dismiss();
  });

  testWidgets('the close button moves to the left in RTL', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Scaffold(),
      ),
    );
    final c = ToastController(overlayResolver: () => key.currentState?.overlay)
      ..show(cfg(duration: null));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.byType(ToastCloseButton)).dx,
      lessThan(tester.getCenter(find.byType(ToastLeadingIcon)).dx),
    );
    expect(
      tester
          .getRect(find.byType(ToastCloseButton))
          .overlaps(tester.getRect(find.byType(ToastLeadingIcon))),
      isFalse,
    );
    c.dismiss();
  });

  testWidgets('a refused clipboard shows no tick', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.setData'
          ? throw PlatformException(code: 'denied')
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final c = await pumpApp(tester);
    c.show(cfg(duration: null).copyWith(referenceId: 'R1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ToastCopyButton));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.check), findsNothing);
    c.dismiss();
  });

  test('restoring twice does not duplicate history', () async {
    final store = MemoryToastHistoryStore();
    final first = ToastHistory(store: store)
      ..addRecord(
        ToastHistoryRecord(
          at: DateTime(2026),
          status: ToastStatus.info,
          title: 'a',
        ),
      );
    await first.flush();
    final history = ToastHistory(store: store);
    await history.restore();
    await history.restore();
    expect(history.records, hasLength(1));
    expect(history.entries, hasLength(1));
  });

  test('lerping to an uncapped width does not throw', () {
    final wide = ToastTheme.light.copyWith(maxWidth: double.infinity);
    expect(ToastTheme.light.lerp(wide, 0.25).maxWidth, 520);
    expect(ToastTheme.light.lerp(wide, 0.75).maxWidth, double.infinity);
  });
}

/// Resolves the controller late, as it is created after the app.
class _Lazy extends NavigatorObserver {
  _Lazy(this.controller);

  final ToastController Function() controller;

  ToastNavigatorObserver get _real =>
      ToastNavigatorObserver(controller: controller());

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) _real.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _real.didPop(route, previousRoute);
}
