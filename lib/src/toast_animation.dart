import 'package:flutter/widgets.dart';

import 'toast_enums.dart';

/// How a toast card enters and leaves. Pick one of the built-ins or subclass
/// to supply your own; [animation] runs 0 to 1 on entry and back on exit.
@immutable
abstract class ToastAnimation {
  const ToastAnimation();

  /// Slide in from the anchored edge with a fade and a slight overshoot.
  static const ToastAnimation slideFade = _SlideFadeAnimation();

  /// Fade only.
  static const ToastAnimation fade = _FadeAnimation();

  /// Grow from the centre of the card while fading.
  static const ToastAnimation scale = _ScaleAnimation();

  /// Appear and disappear instantly.
  static const ToastAnimation none = _NoAnimation();

  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  );
}

class _SlideFadeAnimation extends ToastAnimation {
  const _SlideFadeAnimation();

  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  ) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      // Eased separately from the linear `animation` driving the slide and
      // fade: a little overshoot reads as a toast arriving.
      final value = animation.value;
      final scale = Curves.easeOutBack.transform(value);
      return FadeTransition(
        opacity: animation,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * position.entranceYOffset),
          child: Transform.scale(scale: 0.92 + 0.08 * scale, child: child),
        ),
      );
    },
  );
}

class _FadeAnimation extends ToastAnimation {
  const _FadeAnimation();

  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

class _ScaleAnimation extends ToastAnimation {
  const _ScaleAnimation();

  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  ) => FadeTransition(
    opacity: animation,
    child: ScaleTransition(
      scale: Tween<double>(
        begin: 0.6,
        end: 1,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
      child: child,
    ),
  );
}

class _NoAnimation extends ToastAnimation {
  const _NoAnimation();

  @override
  Widget build(
    BuildContext context,
    Animation<double> animation,
    ToastPosition position,
    Widget child,
  ) => child;
}
