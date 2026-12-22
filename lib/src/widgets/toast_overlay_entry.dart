import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../toast_config.dart';
import '../toast_enums.dart';
import '../toast_strings.dart';
import 'toast_card.dart';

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

  final Duration transitionDuration;

  @override
  State<ToastOverlayEntry> createState() => _ToastOverlayEntryState();
}

class _ToastOverlayEntryState extends State<ToastOverlayEntry>
    with TickerProviderStateMixin {
  /// How far the card has to be dragged, as a fraction of its own height,
  /// before letting go dismisses it.
  static const double _dismissFraction = 0.4;

  /// A flick this fast dismisses regardless of how far it travelled.
  static const double _dismissVelocity = 300;

  late final AnimationController _show;
  AnimationController? _timer;

  /// Listened to by the slide and fade alone, so dragging rebuilds no content.
  final ValueNotifier<double> _drag = ValueNotifier(0);
  double _cardHeight = 0;
  bool _dragging = false;
  bool _hovering = false;

  @override
  void initState() {
    super.initState();
    _show = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
    )..forward();

    _createTimer();

    if (widget.dismissRequested) _dismiss();

    // Announced rather than left to the traversal order: the toast is a live
    // region in an overlay, which a screen reader would otherwise reach only
    // if the user happened to swipe onto it before it auto-dismissed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
  }

  @override
  void didUpdateWidget(ToastOverlayEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An in-place update keeps the running countdown unless it changes it.
    if (oldWidget.config.duration != widget.config.duration) {
      _disposeTimer();
      _createTimer();
    } else {
      _syncTimer();
    }
    if (widget.dismissRequested && !oldWidget.dismissRequested) _dismiss();
    if (oldWidget.config.status != widget.config.status ||
        _message(oldWidget) != _message(widget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
    }
  }

  void _createTimer() {
    final duration = widget.config.duration;
    if (duration == null) return;
    _timer = AnimationController(vsync: this, duration: duration)
      ..addStatusListener(_onTimerStatus);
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
    return config.hasSubtitle ? '$title. ${config.subtitle}' : title;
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
    if (status == AnimationStatus.completed) _dismiss();
  }

  void _dismiss() {
    // The timer can complete after the overlay has already been removed and
    // disposed; touching the controller then throws.
    if (!mounted) return;
    if (_show.status == AnimationStatus.dismissed) return;
    _show.reverse().then((_) {
      if (mounted) widget.onDismissed();
    });
  }

  bool get _paused => _dragging || (_hovering && widget.config.pauseOnHover);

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
    _dismiss();
  }

  void _onDragStart(DragStartDetails _) {
    _dragging = true;
    _syncTimer();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    // Only towards the anchored edge: dragging a top toast downwards, back over
    // the app, would fight the scroll the user probably meant.
    final delta = details.primaryDelta ?? 0;
    final towardsEdge = widget.config.position.isTop ? -delta : delta;
    _drag.value = (_drag.value + towardsEdge).clamp(0.0, 1000.0);
  }

  void _onDragEnd(DragEndDetails details) {
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0;
    final towardsEdge = widget.config.position.isTop ? -velocity : velocity;
    final travelled = _cardHeight > 0 ? _drag.value / _cardHeight : 0;

    if (towardsEdge > _dismissVelocity || travelled > _dismissFraction) {
      _dismiss();
    } else {
      _drag.value = 0;
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _disposeTimer();
    _show.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final isTop = config.position.isTop;

    Widget card = RepaintBoundary(
      child: ToastCard(
        config: config,
        strings: widget.strings,
        animation: _show.view,
        timerAnimation: _timer?.view,
        onDismiss: _dismiss,
        onTap: config.onTap == null ? null : _onTap,
      ),
    );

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

    if (config.dismissible) {
      card = GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        // The drag would otherwise merge the whole card into one semantics
        // node and offer a screen reader a scroll it cannot use; the close
        // button is the accessible way out.
        excludeFromSemantics: true,
        onVerticalDragStart: _onDragStart,
        onVerticalDragUpdate: _onDragUpdate,
        onVerticalDragEnd: _onDragEnd,
        child: _SizeReporter(
          onSize: (size) => _cardHeight = size.height,
          child: ValueListenableBuilder<double>(
            valueListenable: _drag,
            child: card,
            builder: (context, drag, child) {
              final travel = _cardHeight > 0 ? drag / _cardHeight : 0.0;
              final settle = _dragging
                  ? Duration.zero
                  : widget.transitionDuration;
              return AnimatedSlide(
                offset: Offset(0, isTop ? -travel : travel),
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

    return Positioned(
      top: isTop ? 0 : null,
      bottom: isTop ? null : 0,
      left: 0,
      right: 0,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(top: isTop, bottom: !isTop, child: card),
      ),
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
