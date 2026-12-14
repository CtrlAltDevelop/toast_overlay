import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

/// Pumps an app and returns a controller resolving against its navigator.
Future<ToastController> pumpApp(
  WidgetTester tester, {
  int maxStack = 1,
  bool groupSimilar = false,
  int? collapseAfter,
  ToastHistory? history,
}) async {
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigatorKey,
      home: const Scaffold(body: SizedBox.expand()),
    ),
  );
  return ToastController(
    overlayResolver: () => navigatorKey.currentState?.overlay,
    maxStack: maxStack,
    groupSimilar: groupSimilar,
    collapseAfter: collapseAfter,
    history: history,
  );
}

ToastConfig cfg({
  String title = 'Hi',
  ToastStatus status = ToastStatus.info,
  ToastPosition position = ToastPosition.top,
  Duration? duration = const Duration(seconds: 3),
  bool showTimeBar = false,
  ToastAnimation animation = ToastAnimation.slideFade,
  double offset = 0,
  double? progress,
}) => ToastConfig(
  status: status,
  title: title,
  position: position,
  duration: duration,
  showTimeBar: showTimeBar,
  animation: animation,
  offset: offset,
  progress: progress,
);
