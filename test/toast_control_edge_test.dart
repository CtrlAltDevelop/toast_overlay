import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

void main() {
  testWidgets('the observer copes with a page change made during a build', (
    tester,
  ) async {
    final root = GlobalKey<NavigatorState>();
    late ToastController c;
    final observer = ToastNavigatorObserver();
    var second = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: root,
        home: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Navigator(
              observers: [observer],
              pages: [
                const MaterialPage<void>(child: Scaffold()),
                if (second) const MaterialPage<void>(child: Scaffold()),
              ],
              onDidRemovePage: (_) {},
            );
          },
        ),
      ),
    );
    c = ToastController(overlayResolver: () => root.currentState?.overlay);
    Toast.initWith(c);
    addTearDown(Toast.reset);
    c.show(cfg(duration: null));
    await tester.pumpAndSettle();
    rebuild(() => second = true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(c.isShowing, isFalse);
  });

  testWidgets('dismiss() from dispose with a toastCount listener', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    final c = ToastController(overlayResolver: () => key.currentState?.overlay);
    var mounted = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: Column(
          children: [
            ValueListenableBuilder<int>(
              valueListenable: c.toastCount,
              builder: (_, count, _) => Text('count $count'),
            ),
            StatefulBuilder(
              builder: (_, setState) {
                rebuild = setState;
                return mounted
                    ? _OnDispose(c.dismiss)
                    : const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
    c.show(cfg(duration: null));
    await tester.pumpAndSettle();
    expect(find.text('count 1'), findsOneWidget);
    rebuild(() => mounted = false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('count 0'), findsOneWidget);
  });

  testWidgets('the keyboard gap under a centred toast stays tappable', (
    tester,
  ) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    final key = GlobalKey<NavigatorState>();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox.expand(),
        ),
      ),
    );
    final c = ToastController(overlayResolver: () => key.currentState?.overlay)
      ..show(cfg(position: ToastPosition.center, duration: null));
    await tester.pumpAndSettle();
    final below = tester.getBottomLeft(find.byType(ToastCard)).dy + 40;
    await tester.tapAt(Offset(400, below));
    expect(taps, 1);
    c.dismiss();
  });

  testWidgets('different dedupeKeys are never grouped', (tester) async {
    final c = await pumpApp(tester, maxStack: 3, groupSimilar: true);
    final a = c.show(cfg(duration: null).copyWith(dedupeKey: 'a'));
    final b = c.show(cfg(duration: null).copyWith(dedupeKey: 'b'));
    expect(b, isNot(a));
    c.dismiss();
  });

  testWidgets('replacing a queued toast does not vibrate', (tester) async {
    var haptics = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const Scaffold()),
    );
    final c = ToastController(
      overlayResolver: () => key.currentState?.overlay,
      overflow: ToastOverflow.queue,
      haptics: const {ToastStatus.info: ToastHaptic.light},
    );
    final keyed = cfg(duration: null).copyWith(dedupeKey: 'k');
    c.show(cfg(title: 'first', duration: null));
    c.show(keyed);
    c.show(keyed);
    expect(haptics, 1);
    c.dismiss();
  });

  testWidgets('the more chip does not count as a tap outside', (tester) async {
    final c = await pumpApp(tester, maxStack: 2, collapseAfter: 1);
    for (final title in ['a', 'b']) {
      c.show(
        cfg(title: title, duration: null).copyWith(dismissOnTapOutside: true),
      );
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    expect(c.visibleCount, 2);
    c.dismiss();
  });
}

class _OnDispose extends StatefulWidget {
  const _OnDispose(this.onDispose);

  final VoidCallback onDispose;

  @override
  State<_OnDispose> createState() => _OnDisposeState();
}

class _OnDisposeState extends State<_OnDispose> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
