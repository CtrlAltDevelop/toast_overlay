import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'toast_config.dart';
import 'toast_controller.dart';
import 'toast_facade.dart';

/// Dismisses toasts when the user moves to another page, so a message about one
/// screen does not follow them to the next.
///
/// ```dart
/// MaterialApp(navigatorObservers: [ToastNavigatorObserver()]);
/// ```
///
/// Only page routes count: opening a dialog or a bottom sheet leaves toasts up.
class ToastNavigatorObserver extends NavigatorObserver {
  ToastNavigatorObserver({this.controller, this.where});

  /// Whose toasts to dismiss. Null uses [Toast.instance], once initialised.
  final ToastController? controller;

  /// Which toasts to dismiss; null dismisses all of them.
  final bool Function(ToastConfig config)? where;

  void _dismiss(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    final target = controller ?? (Toast.isInitialized ? Toast.instance : null);
    if (target == null) return;
    void dismiss() => target.dismissWhere(where ?? (_) => true);
    // A `Navigator` given new `pages` (go_router) reports it mid-build.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => dismiss());
    } else {
      dismiss();
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // The first route is the app starting, not the user leaving a page.
    if (previousRoute != null) _dismiss(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _dismiss(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _dismiss(newRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _dismiss(route);
}
