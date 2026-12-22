import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'toast_action.dart';
import 'toast_animation.dart';
import 'toast_config.dart';
import 'toast_defaults.dart';
import 'toast_enums.dart';
import 'toast_history.dart';
import 'toast_strings.dart';
import 'widgets/toast_stack.dart';

/// Marks a `duration` argument that was not passed, as null already means
/// "keep it up".
const Duration _unset = Duration(microseconds: -1);

/// Shows toasts in an [Overlay].
///
/// Create one and hold it wherever you keep app-wide services, or use the
/// [Toast] static facade if a single global instance is enough.
class ToastController {
  ToastController({
    required this.overlayResolver,
    this.strings = const ToastStrings(),
    this.stringsBuilder,
    this.logger,
    this.maxStack = 1,
    this.stackSpacing = 8,
    this.groupSimilar = false,
    this.collapseAfter,
    this.defaults = const ToastDefaults(),
    this.haptics = const {},
    this.dismissOnEscape = false,
    ToastHistory? history,
  }) : assert(maxStack >= 1, 'maxStack must be at least 1'),
       history = history ?? ToastHistory();

  /// Resolves the overlay to insert into. Returning null makes [show] a no-op,
  /// which is what you want when no route is mounted yet.
  final OverlayState? Function() overlayResolver;

  /// Static strings, used when [stringsBuilder] is null.
  final ToastStrings strings;

  /// Resolves strings against the toast's own [BuildContext], so they follow
  /// the app's current locale.
  ///
  /// Prefer this over [strings] in a localised app: a controller is usually
  /// created before `runApp`, where no localisations exist yet, and fixed
  /// strings would then never update when the user changes language.
  ///
  /// ```dart
  /// stringsBuilder: (context) {
  ///   final l10n = AppLocalizations.of(context)!;
  ///   return ToastStrings(error: l10n.toastTypeError, /* … */);
  /// },
  /// ```
  final ToastStrings Function(BuildContext context)? stringsBuilder;

  /// Called for every toast shown. Use it to forward to your own logging.
  final ToastLogger? logger;

  /// How many toasts may share the screen.
  ///
  /// The default of 1 replaces the toast on screen with each new one. Raise it
  /// and the toasts stack against their edge instead — a third toast with
  /// `maxStack: 2` pushes the oldest one out.
  final int maxStack;

  /// Gap between two stacked cards. Unused when [maxStack] is 1.
  final double stackSpacing;

  /// Folds a toast identical to one already on screen (same status, title,
  /// subtitle, reference id and position) into that card, which shows a `×N`
  /// count and restarts its countdown, instead of stacking a duplicate.
  final bool groupSimilar;

  /// When set, an edge holding more than this many toasts shows only the
  /// newest ones plus a `+N more` chip; tapping it expands the stack. Hidden
  /// toasts keep their place but are not drawn, so their countdowns restart
  /// when they reappear. Null (the default) shows every toast.
  final int? collapseAfter;

  /// What [showToast] and [track] use for arguments left out.
  final ToastDefaults defaults;

  /// The vibration to play per status when a toast appears, or changes to that
  /// status. A status left out stays silent.
  final Map<ToastStatus, ToastHaptic> haptics;

  /// Lets the Escape key dismiss the newest toast. The key still reaches the
  /// focused widget too.
  final bool dismissOnEscape;

  bool _expanded = false;
  final Map<Object, ToastDismissReason> _reasons = {};

  /// The most recent toasts, for a debug screen.
  final ToastHistory history;

  /// Retired slots kept for reuse, so a busy app does not allocate a notifier
  /// per toast.
  final List<ValueNotifier<ToastConfig>> _slotPool = [];
  static const int _maxPooledSlots = 8;
  int _stackBuilds = 0;

  @visibleForTesting
  int get debugStackBuilds => _stackBuilds;

  @visibleForTesting
  int get debugPooledSlots => _slotPool.length;

  OverlayEntry? _entry;
  OverlayState? _host;
  final List<StackedToast> _stack = [];
  final Set<Object> _dismissing = {};
  int _nextId = 0;

  /// Whether a toast is currently on screen.
  bool get isShowing => _entry != null;

  /// How many toasts are on screen. Never more than [maxStack].
  int get visibleCount => _stack.length;

  /// Shows [config].
  ///
  /// With the default [maxStack] of 1 this replaces the toast on screen;
  /// otherwise the toast joins the stack and the oldest one is dropped once
  /// [maxStack] is exceeded.
  ///
  /// A toast carrying a reference id never auto-dismisses: the user needs time
  /// to copy it, so only the close button removes it.
  ///
  /// Returns the toast's id, which [dismissToast] takes to remove that one
  /// toast. The id is still returned when no overlay was available and nothing
  /// was shown; dismissing it is then a no-op.
  Object show(ToastConfig config) {
    final effective = _normalize(config);

    final entry =
        '${ToastHistory.timestamp()} '
        '[${effective.status.shortName}] ${effective.title}'
        '${effective.hasSubtitle ? ' — ${effective.subtitle}' : ''}';
    history.addRecord(
      ToastHistoryRecord(
        at: DateTime.now(),
        status: effective.status,
        title: effective.title,
        subtitle: effective.subtitle,
        referenceId: effective.referenceId,
      ),
    );
    logger?.call(entry);

    final id = _nextId++;
    final overlay = overlayResolver();
    if (overlay == null) return id;
    // The overlay the stack lives in was torn down, taking the entry with it.
    if (_entry != null && !(_host?.mounted ?? false)) _remove();
    _haptic(effective.status);

    final grouped = groupSimilar ? _group(effective) : null;
    if (grouped != null) {
      _entry?.markNeedsBuild();
      return grouped;
    }

    final removed = maxStack == 1 ? _releaseAll() : <StackedToast>[];
    _stack.add(
      StackedToast(id: id, config: effective, live: _acquire(effective)),
    );
    // Oldest first, so anything over the limit falls off the front.
    if (_stack.length > maxStack) {
      final overflow = _stack.sublist(0, _stack.length - maxStack);
      overflow.forEach(_release);
      removed.addAll(overflow);
      _stack.removeRange(0, _stack.length - maxStack);
    }
    // A toast dropped above never finishes its exit animation, so its id
    // would otherwise sit in `_dismissing` forever.
    _dismissing.removeWhere((id) => !_stack.any((toast) => toast.id == id));

    final overlayEntry = _entry;
    if (overlayEntry == null) {
      final created = OverlayEntry(builder: _buildStack);
      _entry = created;
      _host = overlay;
      overlay.insert(created);
    } else {
      overlayEntry.markNeedsBuild();
    }
    if (dismissOnEscape && !_listening) {
      _listening = true;
      HardwareKeyboard.instance.addHandler(_onKey);
    }
    // Last, so a callback that shows a toast finds the controller consistent.
    _notify(removed, ToastDismissReason.replaced);

    return id;
  }

  static ToastConfig _normalize(ToastConfig config) =>
      config.hasReferenceId ? config.copyWith(clearDuration: true) : config;

  Widget _buildStack(BuildContext context) {
    _stackBuilds++;
    return ToastStack(
      toasts: List.unmodifiable(_stack),
      dismissing: Set.unmodifiable(_dismissing),
      spacing: stackSpacing,
      collapseAfter: _expanded ? null : collapseAfter,
      onExpand: () {
        _expanded = true;
        _entry?.markNeedsBuild();
      },
      strings: (context) => stringsBuilder?.call(context) ?? strings,
      onDismissed: _removeById,
      onDismissStarted: (id, reason) => _reasons.putIfAbsent(id, () => reason),
    );
  }

  /// Folds [config] into a matching on-screen toast, returning its id, or null
  /// when nothing matches.
  Object? _group(ToastConfig config) {
    final index = _stack.indexWhere((t) => _isSimilar(t.config, config));
    if (index == -1) return null;
    final old = _stack[index];
    final merged = config.copyWith(count: old.config.count + 1);
    _stack[index] = StackedToast(
      id: old.id,
      config: merged,
      live: old.live,
      revision: old.revision + 1,
    );
    _slotOf(old)?.value = merged;
    _dismissing.remove(old.id);
    _reasons.remove(old.id);
    return old.id;
  }

  static bool _isSimilar(ToastConfig a, ToastConfig b) =>
      a.status == b.status &&
      a.title == b.title &&
      a.subtitle == b.subtitle &&
      a.referenceId == b.referenceId &&
      a.position == b.position;

  ValueNotifier<ToastConfig> _acquire(ToastConfig config) {
    if (_slotPool.isEmpty) return ValueNotifier(config);
    return _slotPool.removeLast()..value = config;
  }

  ValueNotifier<ToastConfig>? _slotOf(StackedToast toast) =>
      toast.live as ValueNotifier<ToastConfig>?;

  void _release(StackedToast toast) {
    final slot = _slotOf(toast);
    if (slot == null) return;
    if (_slotPool.length < _maxPooledSlots) {
      _slotPool.add(slot);
    } else {
      slot.dispose();
    }
  }

  /// Empties the stack, returning what was on it.
  List<StackedToast> _releaseAll() {
    final removed = _stack.toList();
    removed.forEach(_release);
    _stack.clear();
    return removed;
  }

  void _notify(List<StackedToast> removed, ToastDismissReason fallback) {
    for (final toast in removed) {
      final reason = _reasons.remove(toast.id) ?? fallback;
      toast.config.onDismissed?.call(reason);
    }
  }

  void _haptic(ToastStatus status) {
    final haptic = haptics[status];
    if (haptic == null) return;
    unawaited(switch (haptic) {
      ToastHaptic.light => HapticFeedback.lightImpact(),
      ToastHaptic.medium => HapticFeedback.mediumImpact(),
      ToastHaptic.heavy => HapticFeedback.heavyImpact(),
      ToastHaptic.selection => HapticFeedback.selectionClick(),
      ToastHaptic.vibrate => HapticFeedback.vibrate(),
    });
  }

  bool _listening = false;

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !(_host?.mounted ?? false)) {
      return false;
    }
    for (final toast in _stack.reversed) {
      if (_dismissing.contains(toast.id)) continue;
      _reasons.putIfAbsent(toast.id, () => ToastDismissReason.escape);
      dismissToast(toast.id);
      return true;
    }
    return false;
  }

  void _removeById(Object id) {
    final removed = _stack.where((toast) => toast.id == id).toList();
    removed.forEach(_release);
    _stack.removeWhere((toast) => toast.id == id);
    _dismissing.remove(id);
    if (_stack.isEmpty) {
      _remove();
    } else {
      _entry?.markNeedsBuild();
    }
    _notify(removed, ToastDismissReason.programmatic);
  }

  /// Convenience wrapper around [show].
  Object showToast({
    required ToastStatus status,
    required String title,
    String? subtitle,
    String? referenceId,
    ToastAction? action,
    List<ToastAction> actions = const [],
    VoidCallback? onTap,
    ToastPosition? position,
    double? offset,
    Duration? duration = _unset,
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
  }) => show(
    ToastConfig(
      status: status,
      title: title,
      subtitle: subtitle,
      referenceId: referenceId,
      action: action,
      actions: actions,
      onTap: onTap,
      position: position ?? defaults.position,
      offset: offset ?? defaults.offset,
      duration: duration == _unset ? defaults.duration : duration,
      dismissible: dismissible ?? defaults.dismissible,
      pauseOnHover: pauseOnHover ?? defaults.pauseOnHover,
      progress: progress,
      showTimeBar: showTimeBar ?? defaults.showTimeBar,
      animation: animation ?? defaults.animation,
      group: group,
      onDismissed: onDismissed,
      swipeHorizontally: swipeHorizontally ?? defaults.swipeHorizontally,
      leading: leading,
      contentBuilder: contentBuilder,
      pauseWhenBackgrounded:
          pauseWhenBackgrounded ?? defaults.pauseWhenBackgrounded,
      pauseOnLongPress: pauseOnLongPress ?? defaults.pauseOnLongPress,
    ),
  );

  /// Replaces the content of the on-screen toast [id] with [config], without
  /// restarting its entrance animation or auto-dismiss timer. A different
  /// [ToastConfig.duration] starts a new countdown (or, when null, stops it),
  /// and as in [show] a reference id always stops it.
  ///
  /// Useful for a toast that reports progress — `'Uploading…'` becoming
  /// `'Uploaded'` in place rather than stacking a second toast. Returns false
  /// if [id] is not currently showing (already dismissed, or never shown
  /// because no overlay was available).
  bool updateToast(Object id, ToastConfig config) {
    final index = _stack.indexWhere((toast) => toast.id == id);
    if (index == -1) return false;
    final old = _stack[index];
    config = _normalize(config);
    // Nothing to redraw: skip rebuilding the whole stack.
    if (old.config == config) return true;
    _stack[index] = StackedToast(
      id: id,
      config: config,
      live: old.live,
      revision: old.revision,
    );
    // Only the card changed: let it redraw alone. A move to another anchor
    // changes the layout, which needs the stack.
    if (old.config.status != config.status) _haptic(config.status);
    final slot = _slotOf(old);
    if (slot != null && old.config.position == config.position) {
      slot.value = config;
    } else {
      _entry?.markNeedsBuild();
    }
    return true;
  }

  /// Shows [loading] while [future] runs, then turns the same toast into
  /// [success] — or, if it throws, into an error toast titled by [error]
  /// (default: the error's `toString()`). Returns [future]'s result, and
  /// rethrows its error after showing it, so callers still see the failure.
  ///
  /// The loading toast stays up until the future settles; the result toast
  /// auto-dismisses after the usual three seconds.
  Future<T> track<T>(
    Future<T> future, {
    required String loading,
    required String success,
    String Function(Object error)? error,
    ToastPosition? position,
    double? offset,
  }) async {
    final base = ToastConfig(
      status: ToastStatus.info,
      title: loading,
      position: position ?? defaults.position,
      offset: offset ?? defaults.offset,
      duration: null,
      dismissible: defaults.dismissible,
      swipeHorizontally: defaults.swipeHorizontally,
      pauseOnHover: defaults.pauseOnHover,
      pauseOnLongPress: defaults.pauseOnLongPress,
      pauseWhenBackgrounded: defaults.pauseWhenBackgrounded,
      showTimeBar: defaults.showTimeBar,
      animation: defaults.animation,
    );
    final id = show(base);
    bool result(ToastStatus status, String title) => updateToast(
      id,
      ToastConfig(
        status: status,
        title: title,
        position: base.position,
        offset: base.offset,
        duration: defaults.duration,
        dismissible: base.dismissible,
        swipeHorizontally: base.swipeHorizontally,
        pauseOnHover: base.pauseOnHover,
        pauseOnLongPress: base.pauseOnLongPress,
        pauseWhenBackgrounded: base.pauseWhenBackgrounded,
        showTimeBar: base.showTimeBar,
        animation: base.animation,
      ),
    );
    try {
      final value = await future;
      result(ToastStatus.success, success);
      return value;
    } catch (e) {
      result(ToastStatus.error, error?.call(e) ?? '$e');
      rethrow;
    }
  }

  /// Plays the exit animation on the toast [show] returned [id] for, leaving
  /// any others on screen. Unknown and already-dismissing ids are ignored.
  void dismissToast(Object id) {
    if (_dismissing.contains(id)) return;
    if (!_stack.any((toast) => toast.id == id)) return;
    _dismissing.add(id);
    _entry?.markNeedsBuild();
  }

  /// Plays the exit animation on every toast on screen. Each card removes
  /// itself once its animation finishes; use [dismiss] to cut them immediately.
  void dismissAll() {
    for (final toast in _stack.toList()) {
      dismissToast(toast.id);
    }
  }

  /// Plays the exit animation on every toast whose [ToastConfig.group] is
  /// [group], leaving the rest. Returns how many toasts were asked to go.
  int dismissGroup(String group) {
    final ids = [
      for (final toast in _stack)
        if (toast.config.group == group) toast.id,
    ];
    ids.forEach(dismissToast);
    return ids.length;
  }

  /// Removes every toast on screen immediately, without the exit animation.
  void dismiss() => _remove();

  void _remove() {
    final removed = _releaseAll();
    _dismissing.clear();
    _expanded = false;
    _entry?.remove();
    _entry = null;
    _host = null;
    if (_listening) {
      _listening = false;
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
    _notify(removed, ToastDismissReason.programmatic);
  }
}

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
    Duration? duration = _unset,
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
}
