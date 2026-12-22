import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show kToolbarHeight;

import 'toast_animation.dart';
import 'toast_enums.dart';

/// Controller-wide defaults for [ToastController.showToast] and
/// [ToastController.track]; an argument passed to the call wins. A
/// [ToastConfig] given to [ToastController.show] is used exactly as written.
@immutable
class ToastDefaults {
  const ToastDefaults({
    this.position = ToastPosition.top,
    this.offset = kToolbarHeight,
    this.duration = const Duration(seconds: 3),
    this.dismissible = true,
    this.swipeHorizontally = false,
    this.pauseOnHover = true,
    this.pauseOnLongPress = false,
    this.pauseWhenBackgrounded = false,
    this.showTimeBar = false,
    this.animation = ToastAnimation.slideFade,
  });

  final ToastPosition position;
  final double offset;

  /// Null keeps toasts up until dismissed.
  final Duration? duration;

  final bool dismissible;
  final bool swipeHorizontally;
  final bool pauseOnHover;
  final bool pauseOnLongPress;
  final bool pauseWhenBackgrounded;
  final bool showTimeBar;
  final ToastAnimation animation;
}
