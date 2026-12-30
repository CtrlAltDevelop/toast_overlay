import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import 'toast_action.dart';
import 'toast_animation.dart';
import 'toast_config.dart';
import 'toast_controller.dart';
import 'toast_defaults.dart';
import 'toast_enums.dart';
import 'toast_history.dart';
import 'toast_strings.dart';
import 'unset_duration.dart';

/// A single app-wide [ToastController], for apps that want a global entry
/// point rather than injecting the controller.
///
/// ```dart
/// Toast.init(navigatorKey: navigatorKey);
/// Toast.show(status: ToastStatus.success, title: 'Saved');
/// ```
abstract final class Toast {
  static ToastController? _controller;

  static const _notInitialized =
      'Toast is not initialized. Call Toast.init() before showing a toast.';

  /// The controller [init] created. Throws if [init] has not been called.
  static ToastController get instance {
    final controller = _controller;
    if (controller == null) throw StateError(_notInitialized);
    return controller;
  }

  static bool get isInitialized => _controller != null;

  /// Wires the facade to the app's root navigator.
  static void init({
    required GlobalKey<NavigatorState> navigatorKey,
    ToastStrings strings = const ToastStrings(),
    ToastStrings Function(BuildContext context)? stringsBuilder,
    ToastLogger? logger,
    int maxStack = 1,
    double stackSpacing = 8,
    bool groupSimilar = false,
    int? collapseAfter,
    ToastDefaults defaults = const ToastDefaults(),
    Map<ToastStatus, ToastHaptic> haptics = const {},
    bool dismissOnEscape = false,
    ToastHistory? history,
    ToastOverflow overflow = ToastOverflow.dropOldest,
  }) {
    _controller = ToastController(
      overlayResolver: () => navigatorKey.currentState?.overlay,
      strings: strings,
      stringsBuilder: stringsBuilder,
      logger: logger,
      maxStack: maxStack,
      stackSpacing: stackSpacing,
      groupSimilar: groupSimilar,
      collapseAfter: collapseAfter,
      defaults: defaults,
      haptics: haptics,
      dismissOnEscape: dismissOnEscape,
      history: history,
      overflow: overflow,
    );
  }

  /// Wires the facade to an explicit controller, which is what tests want.
  static void initWith(ToastController controller) => _controller = controller;

  /// Clears the facade. Call between tests to avoid leaking state.
  static void reset() {
    _controller?.dismiss();
    _controller = null;
  }

  /// The most recent toasts, for a debug screen.
  static ToastHistory get history => instance.history;

  static Object show({
    required ToastStatus status,
    required String title,
    String? subtitle,
    String? referenceId,
    ToastAction? action,
    List<ToastAction> actions = const [],
    VoidCallback? onTap,
    ToastPosition? position,
    double? offset,
    Duration? duration = unsetDuration,
    bool? dismissible,
    bool? pauseOnHover,
    double? progress,
    bool? showTimeBar,
    ToastAnimation? animation,
    String? group,
    ValueChanged<ToastDismissReason>? onDismissed,
    bool? swipeHorizontally,
    Widget? leading,
    WidgetBuilder? contentBuilder,
    bool? pauseWhenBackgrounded,
    bool? pauseOnLongPress,
  }) => instance.showToast(
    status: status,
    title: title,
    subtitle: subtitle,
    referenceId: referenceId,
    action: action,
    actions: actions,
    onTap: onTap,
    position: position,
    offset: offset,
    duration: duration,
    dismissible: dismissible,
    pauseOnHover: pauseOnHover,
    progress: progress,
    showTimeBar: showTimeBar,
    animation: animation,
    group: group,
    onDismissed: onDismissed,
    swipeHorizontally: swipeHorizontally,
    leading: leading,
    contentBuilder: contentBuilder,
    pauseWhenBackgrounded: pauseWhenBackgrounded,
    pauseOnLongPress: pauseOnLongPress,
  );

  /// Shows a toast for [future] and resolves it in place — see
  /// [ToastController.track].
  static Future<T> track<T>(
    Future<T> future, {
    required String loading,
    required String success,
    String Function(Object error)? error,
    ToastPosition? position,
    double? offset,
  }) => instance.track(
    future,
    loading: loading,
    success: success,
    error: error,
    position: position,
    offset: offset,
  );

  /// Replaces the content of the on-screen toast [id] with [config] in place.
  static bool updateToast(Object id, ToastConfig config) =>
      instance.updateToast(id, config);

  /// Plays the exit animation on the toast [show] returned [id] for.
  static void dismissToast(Object id) => instance.dismissToast(id);

  /// Plays the exit animation on every toast on screen.
  static void dismissAll() => instance.dismissAll();

  /// See [ToastController.dismissGroup].
  static int dismissGroup(String group) => instance.dismissGroup(group);

  /// Removes every toast on screen immediately, without the exit animation.
  static void dismiss() => instance.dismiss();

  /// See [ToastController.closed].
  static Future<ToastDismissReason?> closed(Object id) => instance.closed(id);

  /// See [ToastController.pause].
  static bool pause(Object id) => instance.pause(id);

  /// See [ToastController.resume].
  static bool resume(Object id) => instance.resume(id);

  /// See [ToastController.pauseAll].
  static void pauseAll() => instance.pauseAll();

  /// See [ToastController.resumeAll].
  static void resumeAll() => instance.resumeAll();

  /// See [ToastController.restartCountdown].
  static bool restartCountdown(Object id) => instance.restartCountdown(id);

  /// See [ToastController.dismissWhere].
  static int dismissWhere(bool Function(ToastConfig config) test) =>
      instance.dismissWhere(test);

  /// See [ToastController.queuedCount].
  static int get queuedCount => instance.queuedCount;

  /// See [ToastController.clearQueue].
  static void clearQueue() => instance.clearQueue();

  /// See [ToastController.toastCount].
  static ValueListenable<int> get toastCount => instance.toastCount;
}
