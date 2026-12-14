import 'package:flutter/painting.dart' show Alignment;

/// Where a toast enters from and anchors to: one of six points, a vertical
/// edge crossed with a horizontal alignment.
///
/// [top] and [bottom] are the centred anchors and keep their original names;
/// [topCenter] and [bottomCenter] alias them.
enum ToastPosition {
  top,
  bottom,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight;

  static const ToastPosition topCenter = top;
  static const ToastPosition bottomCenter = bottom;

  bool get isTop => switch (this) {
    top || topLeft || topRight => true,
    bottom || bottomLeft || bottomRight => false,
  };

  /// Where the card sits along the horizontal axis.
  Alignment get alignment => switch (this) {
    top => Alignment.topCenter,
    bottom => Alignment.bottomCenter,
    topLeft => Alignment.topLeft,
    bottomLeft => Alignment.bottomLeft,
    topRight => Alignment.topRight,
    bottomRight => Alignment.bottomRight,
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
