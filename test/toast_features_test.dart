import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toast_overlay/toast_overlay.dart';

late GlobalKey<NavigatorState> _key;

Future<ToastController> _pump(
  WidgetTester tester, {
  int maxStack = 1,
  ToastDefaults defaults = const ToastDefaults(),
  Map<ToastStatus, ToastHaptic> haptics = const {},
  bool dismissOnEscape = false,
  VoidCallback? onBackgroundTap,
}) async {
  _key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _key,
      home: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onBackgroundTap,
        child: const SizedBox.expand(),
      ),
    ),
  );
  final controller = ToastController(
    overlayResolver: () => _key.currentState?.overlay,
    maxStack: maxStack,
    defaults: defaults,
    haptics: haptics,
    dismissOnEscape: dismissOnEscape,
  );
  addTearDown(controller.dismiss);
  return controller;
}

/// Past the entrance animation without running the countdown out, which
/// `pumpAndSettle` would.
Future<void> _enter(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _elapse(WidgetTester tester, Duration duration) async {
  await tester.pump();
  await tester.pump(duration);
  await tester.pumpAndSettle();
}

void main() {
  group('dismiss reason', () {
    late List<ToastDismissReason> reasons;
    setUp(() => reasons = []);

    Object show(
      ToastController c, {
      Duration? duration,
      bool dismissible = true,
      VoidCallback? onTap,
      ToastAction? action,
    }) => c.showToast(
      status: ToastStatus.info,
      title: 'T',
      duration: duration,
      dismissible: dismissible,
      onTap: onTap,
      action: action,
      onDismissed: reasons.add,
    );

    testWidgets('timeout', (tester) async {
      final c = await _pump(tester);
      show(c, duration: const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(reasons, [ToastDismissReason.timeout]);
    });

    testWidgets('close button, tap, action and swipe', (tester) async {
      final c = await _pump(tester);
      show(c);
      await _enter(tester);
      await tester.tap(find.bySemanticsLabel('Dismiss notification'));
      await tester.pumpAndSettle();
      show(c, onTap: () {});
      await _enter(tester);
      await tester.tap(find.text('T'));
      await tester.pumpAndSettle();
      show(
        c,
        action: ToastAction(label: 'Undo', onPressed: () {}),
      );
      await _enter(tester);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      show(c);
      await _enter(tester);
      await tester.fling(find.text('T'), const Offset(0, -100), 1000);
      await tester.pumpAndSettle();
      expect(reasons, [
        ToastDismissReason.closeButton,
        ToastDismissReason.tap,
        ToastDismissReason.action,
        ToastDismissReason.swipe,
      ]);
    });

    testWidgets('replaced and programmatic, once each', (tester) async {
      final c = await _pump(tester);
      show(c);
      final second = show(c);
      expect(reasons, [ToastDismissReason.replaced]);
      await _enter(tester);
      c.dismissToast(second);
      await tester.pumpAndSettle();
      show(c);
      c.dismiss();
      expect(reasons, [
        ToastDismissReason.replaced,
        ToastDismissReason.programmatic,
        ToastDismissReason.programmatic,
      ]);
    });
  });

  group('horizontal swipe', () {
    Future<void> fling(WidgetTester tester, double dx) async {
      await tester.fling(find.text('T'), Offset(dx, 0), 1000);
      await tester.pumpAndSettle();
    }

    Future<void> show(
      WidgetTester tester,
      ToastPosition position, {
      bool enabled = true,
    }) async {
      final c = await _pump(tester);
      c.showToast(
        status: ToastStatus.info,
        title: 'T',
        position: position,
        duration: null,
        swipeHorizontally: enabled,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('is off by default', (tester) async {
      await show(tester, ToastPosition.top, enabled: false);
      await fling(tester, 300);
      expect(find.text('T'), findsOneWidget);
    });

    testWidgets('goes either way for a centred anchor', (tester) async {
      await show(tester, ToastPosition.bottom);
      await fling(tester, -300);
      expect(find.text('T'), findsNothing);
    });

    testWidgets('goes only towards the side of a corner', (tester) async {
      await show(tester, ToastPosition.topRight);
      await fling(tester, -300);
      expect(find.text('T'), findsOneWidget);
      await fling(tester, 300);
      expect(find.text('T'), findsNothing);
    });
  });

  testWidgets('center anchor sits mid-screen and leaves the app usable', (
    tester,
  ) async {
    var taps = 0;
    final c = await _pump(tester, onBackgroundTap: () => taps++);
    c.show(
      const ToastConfig(
        status: ToastStatus.info,
        title: 'T',
        position: ToastPosition.center,
        duration: null,
        offset: 100,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(ToastCard)).dy, closeTo(300, 1));
    await tester.tapAt(const Offset(400, 50));
    await tester.tapAt(const Offset(400, 550));
    expect(taps, 2);

    // The unstacked widget anchors the same way.
    c.dismiss();
    _key.currentState!.overlay!.insert(
      OverlayEntry(
        builder: (_) => ToastOverlayEntry(
          config: const ToastConfig(
            status: ToastStatus.info,
            title: 'solo',
            position: ToastPosition.center,
            duration: null,
          ),
          strings: const ToastStrings(),
          onDismissed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.byType(ToastCard)).dy, closeTo(300, 1));
    await tester.tapAt(const Offset(400, 50));
    expect(taps, 3);
  });

  testWidgets('custom leading widget and content builder', (tester) async {
    final c = await _pump(tester);
    c.showToast(
      status: ToastStatus.info,
      title: 'T',
      duration: null,
      leading: const Text('avatar'),
      contentBuilder: (_) => const Text('custom body'),
    );
    await tester.pumpAndSettle();
    expect(find.text('avatar'), findsOneWidget);
    expect(find.text('custom body'), findsOneWidget);
    expect(find.text('T'), findsNothing);
    expect(find.byType(ToastLeadingIcon), findsNothing);
    expect(find.byType(ToastCloseButton), findsOneWidget);
  });

  testWidgets('countdown holds while the app is backgrounded', (tester) async {
    final c = await _pump(
      tester,
      defaults: const ToastDefaults(pauseWhenBackgrounded: true),
    );
    void lifecycle(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    c.showToast(status: ToastStatus.info, title: 'T');
    await _enter(tester);
    lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    await tester.pump(const Duration(seconds: 10));
    lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('T'), findsOneWidget);
    await _elapse(tester, const Duration(seconds: 3));
    expect(find.text('T'), findsNothing);
  });

  testWidgets('long press holds the countdown', (tester) async {
    final c = await _pump(tester);
    c.showToast(status: ToastStatus.info, title: 'T', pauseOnLongPress: true);
    await _enter(tester);
    final gesture = await tester.startGesture(tester.getCenter(find.text('T')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('T'), findsOneWidget);
    await gesture.up();
    await _elapse(tester, const Duration(seconds: 3));
    expect(find.text('T'), findsNothing);
  });

  testWidgets('haptics follow the status map', (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add(call.arguments);
        }
        return null;
      },
    );
    final c = await _pump(
      tester,
      haptics: {ToastStatus.error: ToastHaptic.heavy},
    );
    final id = c.showToast(status: ToastStatus.info, title: 'a');
    expect(calls, isEmpty);
    c.updateToast(id, const ToastConfig(status: ToastStatus.error, title: 'b'));
    c.showToast(status: ToastStatus.error, title: 'c');
    expect(calls, [
      'HapticFeedbackType.heavyImpact',
      'HapticFeedbackType.heavyImpact',
    ]);
  });

  testWidgets('escape dismisses the newest toast first', (tester) async {
    final c = await _pump(tester, maxStack: 2, dismissOnEscape: true);
    final reasons = <ToastDismissReason>[];
    for (final title in ['old', 'new']) {
      c.showToast(
        status: ToastStatus.info,
        title: title,
        duration: null,
        onDismissed: reasons.add,
      );
    }
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('new'), findsNothing);
    expect(find.text('old'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('old'), findsNothing);
    expect(reasons, [ToastDismissReason.escape, ToastDismissReason.escape]);
  });

  testWidgets('controller defaults apply unless the call overrides', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      maxStack: 3,
      defaults: const ToastDefaults(
        position: ToastPosition.bottom,
        duration: null,
        showTimeBar: true,
      ),
    );
    c.showToast(status: ToastStatus.info, title: 'sticky');
    c.showToast(
      status: ToastStatus.info,
      title: 'brief',
      position: ToastPosition.top,
      duration: const Duration(seconds: 1),
    );
    await _enter(tester);
    expect(tester.getCenter(find.text('sticky')).dy, greaterThan(300));
    expect(tester.getCenter(find.text('brief')).dy, lessThan(300));
    await _elapse(tester, const Duration(seconds: 2));
    expect(find.text('sticky'), findsOneWidget);
    expect(find.text('brief'), findsNothing);
  });
}
