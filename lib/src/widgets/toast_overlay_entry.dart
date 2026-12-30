import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../toast_config.dart';
import '../toast_enums.dart';
import '../toast_strings.dart';
import '../toast_theme.dart';
import 'toast_card.dart';
import 'toast_keyboard_inset.dart';

/// Owns the show/dismiss animations, the auto-dismiss timer and the swipe
/// gesture for one toast.
class ToastOverlayEntry extends StatefulWidget {
  const ToastOverlayEntry({
    super.key,
    required this.config,
    required this.strings,
    required this.onDismissed,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.dismissRequested = false,
    this.anchored = true,
    this.onDismissStarted,
    this.paused = false,
    this.countdownRestarts = 0,
  });

  /// A toast that is laid out by a [ToastStack] instead of anchoring itself to
  /// a screen edge.
  const ToastOverlayEntry.stacked({
    super.key,
    required this.config,
    required this.strings,
    required this.onDismissed,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.dismissRequested = false,
    this.onDismissStarted,
    this.paused = false,
    this.countdownRestarts = 0,
  }) : anchored = false;

  final ToastConfig config;
  final ToastStrings strings;

  /// Whether this entry positions itself against the screen edge. False when a
  /// [ToastStack] owns the layout.
  final bool anchored;

  /// Flipped to true by the host to ask this toast to play its exit animation
  /// — how [ToastController.dismissToast] reaches one card in a stack.
  final bool dismissRequested;

  /// Called once the exit animation has finished.
  final VoidCallback onDismissed;

  /// Called once, with the reason, when the toast begins to leave.
  final ValueChanged<ToastDismissReason>? onDismissStarted;

  final Duration transitionDuration;

  /// Holds the countdown while true.
  final bool paused;

  /// A change to this starts the countdown again from full.
  final int countdownRestarts;

  @override
  State<ToastOverlayEntry> createState() => _ToastOverlayEntryState();
}

class _ToastOverlayEntryState extends State<ToastOverlayEntry>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// How far the card has to be dragged, as a fraction of its own height,
  /// before letting go dismisses it.
  static const double _dismissFraction = 0.4;

  /// A flick this fast dismisses regardless of how far it travelled.
  static const double _dismissVelocity = 300;

  static const double _maxDrag = 1000;

  late final AnimationController _show;
  AnimationController? _timer;

  /// Listened to by the slide and fade alone, so dragging rebuilds no content.
  /// `dx` is the sideways drag; `dy` is towards the anchored edge (plain
  /// downwards for a centre toast, which has none).
  final ValueNotifier<Offset> _drag = ValueNotifier(Offset.zero);
  double _cardHeight = 0;
  bool _dragging = false;
  bool _hovering = false;
  bool _held = false;
  bool _backgrounded = false;
  bool _leaving = false;
  double _cardWidth = 0;
  double _rowWidth = 0;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
    )..forward();

    WidgetsBinding.instance.addObserver(this);
    _backgrounded = _isBackground(WidgetsBinding.instance.lifecycleState);
    _createTimer();

    if (widget.dismissRequested) _dismiss(ToastDismissReason.programmatic);

    // Announced rather than left to the traversal order: the toast is a live
    // region in an overlay, which a screen reader would otherwise reach only
    // if the user happened to swipe onto it before it auto-dismissed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
  }

  @override
  void didUpdateWidget(ToastOverlayEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An in-place update keeps the running countdown unless it changes it.
    if (oldWidget.config.duration != widget.config.duration ||
        oldWidget.config.persistForScreenReaders !=
            widget.config.persistForScreenReaders) {
      _disposeTimer();
      _createTimer();
    } else {
      if (oldWidget.countdownRestarts != widget.countdownRestarts) {
        _timer?.reset();
      }
      _syncTimer();
    }
    if (widget.dismissRequested && !oldWidget.dismissRequested) {
      _dismiss(ToastDismissReason.programmatic);
    }
    if (oldWidget.config.status != widget.config.status ||
        _message(oldWidget) != _message(widget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
    }
  }

  void _createTimer() {
    final duration = widget.config.duration;
    if (duration == null) return;
    if (widget.config.persistForScreenReaders &&
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation) {
      return;
    }
    // Preserved: by default "remove animations" runs a controller 20 times
    // faster, which would close a 3s toast after 150ms.
    _timer = AnimationController(
      vsync: this,
      duration: duration,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_onTimerStatus);
    _syncTimer();
  }

  void _disposeTimer() {
    _timer?.removeStatusListener(_onTimerStatus);
    _timer?.dispose();
    _timer = null;
  }

  static String _message(ToastOverlayEntry entry) {
    final config = entry.config;
    final title = config.title.isNotEmpty
        ? config.title
        : entry.strings.defaultTitle(config.status);
    return config.announcement ??
        (config.hasSubtitle ? '$title. ${config.subtitle}' : title);
  }

  void _announce() {
    if (!mounted) return;
    // Android deprecated announcement events — TalkBack clears its queue for
    // them — so platforms that would rather read the live region are left to.
    if (!MediaQuery.supportsAnnounceOf(context)) return;
    final config = widget.config;
    SemanticsService.sendAnnouncement(
      View.of(context),
      _message(widget),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
      assertiveness: config.status == ToastStatus.error
          ? Assertiveness.assertive
          : Assertiveness.polite,
    );
  }

  void _onTimerStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _dismiss(ToastDismissReason.timeout);
    }
  }

  static bool _isBackground(AppLifecycleState? state) =>
      state == AppLifecycleState.hidden ||
      state == AppLifecycleState.paused ||
      state == AppLifecycleState.detached;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgrounded = _isBackground(state);
    _syncTimer();
  }

  void _dismiss(ToastDismissReason reason) {
    // The timer can complete after the overlay has already been removed and
    // disposed; touching the controller then throws.
    if (!mounted) return;
    if (_leaving || _show.status == AnimationStatus.dismissed) return;
    _leaving = true;
    widget.onDismissStarted?.call(reason);
    _show.reverse().then((_) {
      if (mounted) widget.onDismissed();
    });
  }

  bool get _paused =>
      widget.paused ||
      _dragging ||
      (_hovering && widget.config.pauseOnHover) ||
      (_held && widget.config.pauseOnLongPress) ||
      (_backgrounded && widget.config.pauseWhenBackgrounded);

  /// Stops the countdown while anything holds it, and otherwise resumes it from
  /// where it stopped.
  void _syncTimer() {
    final timer = _timer;
    if (timer == null) return;
    if (_paused) {
      timer.stop();
    } else if (!timer.isAnimating && timer.value < 1) {
      timer.forward();
    }
  }

  void _onTap() {
    widget.config.onTap?.call();
    _dismiss(ToastDismissReason.tap);
  }

  void _onDragStart(DragStartDetails _) {
    _dragging = true;
    _syncTimer();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    final position = widget.config.position;
    // Only towards the anchored edge: dragging a top toast downwards, back over
    // the app, would fight the scroll the user probably meant.
    final dy = position == ToastPosition.center
        ? (_drag.value.dy + delta).clamp(-_maxDrag, _maxDrag)
        : (_drag.value.dy + (position.isTop ? -delta : delta)).clamp(
            0.0,
            _maxDrag,
          );
    _drag.value = Offset(_drag.value.dx, dy);
  }

  void _onSideDragUpdate(DragUpdateDetails details) {
    final side = widget.config.position.alignment.x;
    final dx = (_drag.value.dx + (details.primaryDelta ?? 0)).clamp(
      side > 0 ? 0.0 : -_maxDrag,
      side < 0 ? 0.0 : _maxDrag,
    );
    _drag.value = Offset(dx, _drag.value.dy);
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final position = widget.config.position;
    final towardsEdge = position == ToastPosition.center
        ? velocity * _drag.value.dy.sign
        : (position.isTop ? -velocity : velocity);
    _finishDrag(towardsEdge, _drag.value.dy.abs(), _cardHeight);
  }

  void _onSideDragEnd(DragEndDetails details) {
    final velocity = (details.primaryVelocity ?? 0) * _drag.value.dx.sign;
    _finishDrag(velocity, _drag.value.dx.abs(), _cardWidth);
  }

  void _finishDrag(double velocity, double dragged, double extent) {
    _dragging = false;
    final travelled = extent > 0 ? dragged / extent : 0;

    if (velocity > _dismissVelocity || travelled > _dismissFraction) {
      _dismiss(ToastDismissReason.swipe);
    } else {
      _cancelDrag();
    }
  }

  void _cancelDrag() {
    _dragging = false;
    _drag.value = Offset.zero;
    _syncTimer();
  }

  void _setHeld(bool held) {
    _held = held;
    _syncTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeTimer();
    _show.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final isTop = config.position.isTop;
    final isCenter = config.position == ToastPosition.center;
    final maxWidth = ToastTheme.of(context).maxWidth;

    Widget card = RepaintBoundary(
      child: ToastCard(
        config: config,
        strings: widget.strings,
        margin: EdgeInsets.symmetric(horizontal: config.horizontalMargin),
        animation: _show.view,
        timerAnimation: _timer?.view,
        onDismiss: () => _dismiss(ToastDismissReason.closeButton),
        onActionDismiss: () => _dismiss(ToastDismissReason.action),
        onTap: config.onTap == null ? null : _onTap,
      ),
    );

    // One group for all toasts, so tapping a neighbour is not "outside".
    card = TapRegion(
      groupId: ToastOverlayEntry,
      onTapOutside: config.dismissOnTapOutside
          ? (_) => _dismiss(ToastDismissReason.programmatic)
          : null,
      child: card,
    );

    if (!config.showCloseButton && config.dismissible) {
      card = Semantics(
        container: true,
        explicitChildNodes: true,
        onDismiss: () => _dismiss(ToastDismissReason.closeButton),
        child: card,
      );
    }

    // Tracked without a duration too: an update may start a countdown under a
    // pointer that is already resting on the card.
    if (config.pauseOnHover) {
      card = MouseRegion(
        onEnter: (_) {
          _hovering = true;
          _syncTimer();
        },
        onExit: (_) {
          _hovering = false;
          _syncTimer();
        },
        child: card,
      );
    }

    if (config.pauseOnLongPress) {
      card = GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        excludeFromSemantics: true,
        onLongPressStart: (_) => _setHeld(true),
        onLongPressEnd: (_) => _setHeld(false),
        child: card,
      );
    }

    if (config.dismissible) {
      final sideways = config.swipeHorizontally;
      card = GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        // The drag would otherwise merge the whole card into one semantics
        // node and offer a screen reader a scroll it cannot use; the close
        // button is the accessible way out.
        excludeFromSemantics: true,
        onVerticalDragStart: _onDragStart,
        onVerticalDragUpdate: _onDragUpdate,
        onVerticalDragEnd: _onDragEnd,
        onHorizontalDragStart: sideways ? _onDragStart : null,
        onHorizontalDragUpdate: sideways ? _onSideDragUpdate : null,
        onHorizontalDragEnd: sideways ? _onSideDragEnd : null,
        child: _SizeReporter(
          onSize: (size) {
            _cardHeight = size.height;
            _rowWidth = size.width;
            // The reported row spans the screen; the card is capped.
            _cardWidth = math.min(size.width, maxWidth);
          },
          child: ValueListenableBuilder<Offset>(
            valueListenable: _drag,
            child: card,
            builder: (context, drag, child) {
              final y = _cardHeight > 0 ? drag.dy / _cardHeight : 0.0;
              final x = _cardWidth > 0 ? drag.dx / _cardWidth : 0.0;
              final travel = math.max(x.abs(), y.abs());
              final settle = _dragging
                  ? Duration.zero
                  : widget.transitionDuration;
              return AnimatedSlide(
                // The slide is relative to the full row, not the capped card.
                offset: Offset(
                  _rowWidth > 0 ? drag.dx / _rowWidth : 0,
                  isTop ? -y : y,
                ),
                duration: settle,
                curve: Curves.easeOut,
                // Fades out over the same travel that triggers a dismiss, so
                // letting go partway through already looks like it is on its
                // way out rather than snapping away at the threshold.
                child: AnimatedOpacity(
                  opacity: 1 - (travel / _dismissFraction).clamp(0.0, 1.0),
                  duration: settle,
                  curve: Curves.easeOut,
                  child: child,
                ),
              );
            },
          ),
        ),
      );
    }

    // Inside a stack the host already supplies the Material and the SafeArea,
    // and lays the cards out in a column.
    if (!widget.anchored) return card;

    final surface = Material(
      color: Colors.transparent,
      child: SafeArea(top: isTop, bottom: !isTop, child: card),
    );
    if (isCenter) {
      return Positioned.fill(
        child: ToastKeyboardInset(
          position: config.position,
          child: Center(child: surface),
        ),
      );
    }
    return Positioned(
      top: isTop ? 0 : null,
      bottom: isTop ? null : 0,
      left: 0,
      right: 0,
      child: ToastKeyboardInset(position: config.position, child: surface),
    );
  }
}

/// Reports its child's laid-out size, so the swipe can be measured against the
/// card's own height rather than a guess.
class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  _RenderSizeReporter createRenderObject(BuildContext context) =>
      _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReporter render) =>
      render.onSize = onSize;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size != _last) {
      _last = size;
      onSize(size);
    }
  }
}
