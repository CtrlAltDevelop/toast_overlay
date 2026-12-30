import 'package:flutter/painting.dart' show Alignment;

/// Where a toast enters from and anchors to: one of six edge points, a
/// vertical edge crossed with a horizontal alignment, or the [center].
///
/// [top] and [bottom] are the centred anchors and keep their original names;
/// [topCenter] and [bottomCenter] alias them.
enum ToastPosition {
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,

  /// The middle of the screen. [ToastConfig.offset] does not apply.
  center;

  static const ToastPosition topCenter = top;
  static const ToastPosition bottomCenter = bottom;

  bool get isTop => switch (this) {
    top || topLeft || topRight => true,
    bottom || bottomLeft || bottomRight || center => false,
  };

  /// Where the card sits along the horizontal axis.
  Alignment get alignment => switch (this) {
    top => Alignment.topCenter,
    bottom => Alignment.bottomCenter,
    topLeft => Alignment.topLeft,
    bottomLeft => Alignment.bottomLeft,
    topRight => Alignment.topRight,
    bottomRight => Alignment.bottomRight,
    center => Alignment.center,
  };

  /// The vertical distance the toast travels while animating in. Negative for
  /// top anchors so it slides down into place, positive for bottom anchors so
  /// it slides up.
  double get entranceYOffset => isTop ? -20 : 20;

  /// A stable label for logging and tests.
  String get shortName => name;
}

/// The severity of a toast, which selects its colours, icon and default title.
enum ToastStatus {
  error,
  success,
  info,
  warning;

  /// A stable label for logging and tests.
  String get shortName => switch (this) {
    ToastStatus.error => 'error',
    ToastStatus.success => 'success',
    ToastStatus.info => 'info',
    ToastStatus.warning => 'warning',
  };
}

/// Why a toast left the screen, as passed to [ToastConfig.onDismissed].
enum ToastDismissReason {
  /// Its countdown ran out.
  timeout,

  /// The close button was pressed.
  closeButton,

  /// It was swiped away.
  swipe,

  /// Its body was tapped ([ToastConfig.onTap]).
  tap,

  /// One of its action buttons was pressed.
  action,

  /// Escape was pressed.
  escape,

  /// A newer toast took its place or pushed it out of the stack.
  replaced,

  /// The app dismissed it, or its overlay was torn down.
  programmatic,
}

/// The vibration played when a toast appears.
enum ToastHaptic { light, medium, heavy, selection, vibrate }

/// What a controller does with a new toast when `maxStack` are already up.
enum ToastOverflow {
  /// The oldest toast leaves to make room. With `maxStack: 1`, each new toast
  /// replaces the one on screen.
  dropOldest,

  /// The new toast waits its turn and appears when one leaves. A toast that
  /// never auto-dismisses holds its place until the user or the app closes it.
  queue,
}
