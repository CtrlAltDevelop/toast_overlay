import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'toast_action.dart';
import 'toast_animation.dart';
import 'toast_config.dart';
import 'toast_defaults.dart';
import 'toast_enums.dart';
import 'toast_history.dart';
import 'toast_strings.dart';
import 'unset_duration.dart';
import 'widgets/toast_stack.dart';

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
    this.overflow = ToastOverflow.dropOldest,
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

  /// What happens to a new toast when [maxStack] toasts are already up.
  final ToastOverflow overflow;

  bool _expanded = false;
  final List<StackedToast> _queue = [];
  final Set<Object> _held = {};
  final Map<Object, Completer<ToastDismissReason?>> _closed = {};
  final ValueNotifier<int> _count = ValueNotifier(0);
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

  /// How many toasts are waiting for room under [ToastOverflow.queue].
  int get queuedCount => _queue.length;

  /// [visibleCount] as a listenable, to move a FAB out of the way or show a
  /// badge without polling.
  ValueListenable<int> get toastCount => _count;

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
  Object show(ToastConfig config) => _show(config, group: groupSimilar);

  Object _show(ToastConfig config, {required bool group}) {
    final effective = _normalize(config);

    final record = ToastHistoryRecord(
      at: DateTime.now(),
      status: effective.status,
      title: effective.title,
      subtitle: effective.subtitle,
      referenceId: effective.referenceId,
    );
    history.addRecord(record);
    logger?.call(record.format());

    final id = _nextId++;
    final overlay = overlayResolver();
    if (overlay == null) return id;
    // The overlay the stack lives in was torn down, taking the entry with it.
    if (_entry != null && !(_host?.mounted ?? false)) _remove();

    final existing =
        _replaceKeyed(effective) ?? (group ? _group(effective) : null);
    if (existing != null) {
      // A toast still waiting in the queue has not appeared.
      if (_stack.any((toast) => toast.id == existing)) {
        _haptic(effective.status);
      }
      _entry?.markNeedsBuild();
      return existing;
    }

    if (overflow == ToastOverflow.queue && _stack.length >= maxStack) {
      _queue.add(StackedToast(id: id, config: effective));
      return id;
    }
    _haptic(effective.status);

    final removed = maxStack == 1 ? _releaseAll() : <StackedToast>[];
    _stack.add(
      StackedToast(id: id, config: effective, live: _acquire(effective)),
    );
    // Oldest first, so anything over the limit falls off the front.
    if (_stack.length > maxStack) {
      final overflowing = _stack.sublist(0, _stack.length - maxStack);
      overflowing.forEach(_release);
      removed.addAll(overflowing);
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
    _updateCount();
    // Last, so a callback that shows a toast finds the controller consistent.
    _notify(removed, ToastDismissReason.replaced);

    return id;
  }

  /// Puts [config] into the toast sharing its [ToastConfig.dedupeKey], with a
  /// fresh countdown, returning that toast's id, or null when there is none.
  Object? _replaceKeyed(ToastConfig config) {
    final key = config.dedupeKey;
    if (key == null) return null;
    bool matches(StackedToast toast) => toast.config.dedupeKey == key;

    final index = _stack.indexWhere(matches);
    if (index == -1) {
      final queued = _queue.indexWhere(matches);
      if (queued == -1) return null;
      final id = _queue[queued].id;
      _queue[queued] = StackedToast(id: id, config: config);
      return id;
    }
    final old = _stack[index];
    // A card already on its way out needs a fresh state to come back.
    final leaving =
        _dismissing.remove(old.id) | (_reasons.remove(old.id) != null);
    _stack[index] = StackedToast(
      id: old.id,
      config: config,
      live: old.live,
      revision: leaving ? old.revision + 1 : old.revision,
      restarts: old.restarts + 1,
    );
    _slotOf(old)?.value = config;
    return old.id;
  }

  static ToastConfig _normalize(ToastConfig config) =>
      config.hasReferenceId ? config.copyWith(clearDuration: true) : config;

  Widget _buildStack(BuildContext context) {
    _stackBuilds++;
    return ToastStack(
      toasts: List.unmodifiable(_stack),
      dismissing: Set.unmodifiable(_dismissing),
      paused: Set.unmodifiable(_held),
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
    if (index == -1) {
      final queued = _queue.indexWhere((t) => _isSimilar(t.config, config));
      if (queued == -1) return null;
      final old = _queue[queued];
      _queue[queued] = StackedToast(
        id: old.id,
        config: config.copyWith(count: old.config.count + 1),
      );
      return old.id;
    }
    final old = _stack[index];
    final merged = config.copyWith(count: old.config.count + 1);
    _stack[index] = StackedToast(
      id: old.id,
      config: merged,
      live: old.live,
      revision: old.revision + 1,
      restarts: old.restarts,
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
      a.position == b.position &&
      a.dedupeKey == b.dedupeKey;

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
      _held.remove(toast.id);
      _closed.remove(toast.id)?.complete(reason);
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
    _promote();
    if (_stack.isEmpty) {
      _teardown();
    } else {
      _entry?.markNeedsBuild();
    }
    _updateCount();
    _notify(removed, ToastDismissReason.programmatic);
  }

  /// Publishes [toastCount]. Its listeners rebuild, which the framework forbids
  /// while it is building, as when [dismiss] is called from a `dispose`.
  void _updateCount() {
    if (_count.value == _stack.length) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => _count.value = _stack.length);
    } else {
      _count.value = _stack.length;
    }
  }

  /// Moves waiting toasts onto the screen while there is room.
  void _promote() {
    while (_queue.isNotEmpty && _stack.length < maxStack) {
      final next = _queue.removeAt(0);
      _stack.add(
        StackedToast(
          id: next.id,
          config: next.config,
          live: _acquire(next.config),
        ),
      );
      _haptic(next.config.status);
    }
  }

  List<StackedToast> _takeQueued(bool Function(StackedToast toast) test) {
    final taken = _queue.where(test).toList();
    _queue.removeWhere(taken.contains);
    return taken;
  }

  ToastConfig _defaulted(ToastStatus status, String title) => ToastConfig(
    status: status,
    title: title,
    position: defaults.position,
    offset: defaults.offset,
    duration: defaults.duration,
    dismissible: defaults.dismissible,
    swipeHorizontally: defaults.swipeHorizontally,
    pauseOnHover: defaults.pauseOnHover,
    pauseOnLongPress: defaults.pauseOnLongPress,
    pauseWhenBackgrounded: defaults.pauseWhenBackgrounded,
    showTimeBar: defaults.showTimeBar,
    animation: defaults.animation,
    showCloseButton: defaults.showCloseButton,
    titleMaxLines: defaults.titleMaxLines,
    subtitleMaxLines: defaults.subtitleMaxLines,
    horizontalMargin: defaults.horizontalMargin,
    persistForScreenReaders: defaults.persistForScreenReaders,
    dismissOnTapOutside: defaults.dismissOnTapOutside,
  );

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
  }) => show(
    _defaulted(status, title).copyWith(
      subtitle: subtitle,
      referenceId: referenceId,
      action: action,
      actions: actions,
      onTap: onTap,
      position: position,
      offset: offset,
      duration: duration == unsetDuration ? null : duration,
      clearDuration: duration == null,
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
    ),
  );

  /// Replaces the content of the on-screen toast [id] with [config], without
  /// restarting its entrance animation or auto-dismiss timer. A different
  /// [ToastConfig.duration] starts a new countdown (or, when null, stops it),
  /// and as in [show] a reference id always stops it.
  ///
  /// Useful for a toast that reports progress — `'Uploading…'` becoming
  /// `'Uploaded'` in place rather than stacking a second toast. Returns false
  /// if [id] is neither showing nor queued (already dismissed, or never shown
  /// because no overlay was available).
  bool updateToast(Object id, ToastConfig config) {
    config = _normalize(config);
    final index = _stack.indexWhere((toast) => toast.id == id);
    if (index == -1) {
      final queued = _queue.indexWhere((toast) => toast.id == id);
      if (queued == -1) return false;
      _queue[queued] = StackedToast(id: id, config: config);
      return true;
    }
    final old = _stack[index];
    // Nothing to redraw: skip rebuilding the whole stack.
    if (old.config == config) return true;
    _stack[index] = StackedToast(
      id: id,
      config: config,
      live: old.live,
      revision: old.revision,
      restarts: old.restarts,
    );
    if (old.config.status != config.status) _haptic(config.status);
    // The card redraws alone. A move to another anchor also changes the
    // layout, which needs the stack.
    _slotOf(old)?.value = config;
    if (old.config.position != config.position) _entry?.markNeedsBuild();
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
    final base = _defaulted(
      ToastStatus.info,
      loading,
    ).copyWith(position: position, offset: offset, clearDuration: true);
    // Never grouped: two operations sharing a title would share one card, and
    // the first to finish would report for both.
    final id = _show(base, group: false);
    bool result(ToastStatus status, String title) => updateToast(
      id,
      base.copyWith(status: status, title: title, duration: defaults.duration),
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

  /// Completes with the reason once the toast [id] has left the screen (or
  /// the queue). Completes with null straight away when [id] is in neither.
  Future<ToastDismissReason?> closed(Object id) {
    if (!_isLive(id)) return Future.value();
    return (_closed[id] ??= Completer()).future;
  }

  bool _isLive(Object id) =>
      _stack.any((toast) => toast.id == id) ||
      _queue.any((toast) => toast.id == id);

  /// Holds the countdown of toast [id] until [resume]. Returns false when [id]
  /// is neither showing nor queued.
  bool pause(Object id) {
    if (!_isLive(id)) return false;
    if (_held.add(id)) _entry?.markNeedsBuild();
    return true;
  }

  /// Releases a [pause]. Returns false when [id] was not paused.
  bool resume(Object id) {
    if (!_held.remove(id)) return false;
    _entry?.markNeedsBuild();
    return true;
  }

  /// Pauses every toast showing or queued now; later ones run as usual.
  void pauseAll() {
    for (final toast in [..._stack, ..._queue]) {
      pause(toast.id);
    }
  }

  /// Releases every [pause].
  void resumeAll() {
    if (_held.isEmpty) return;
    _held.clear();
    _entry?.markNeedsBuild();
  }

  /// Starts the countdown of the on-screen toast [id] again from full. Returns
  /// false when [id] is not on screen.
  bool restartCountdown(Object id) {
    final index = _stack.indexWhere((toast) => toast.id == id);
    if (index == -1) return false;
    final old = _stack[index];
    _stack[index] = StackedToast(
      id: id,
      config: old.config,
      live: old.live,
      revision: old.revision,
      restarts: old.restarts + 1,
    );
    _entry?.markNeedsBuild();
    return true;
  }

  /// Plays the exit animation on the toast [show] returned [id] for, leaving
  /// any others on screen. A queued toast is simply dropped. Unknown and
  /// already-dismissing ids are ignored.
  void dismissToast(Object id) {
    final queued = _takeQueued((toast) => toast.id == id);
    if (queued.isNotEmpty) {
      _notify(queued, ToastDismissReason.programmatic);
      return;
    }
    if (_dismissing.contains(id)) return;
    final index = _stack.indexWhere((toast) => toast.id == id);
    if (index == -1) return;
    // A collapsed card is not drawn, so it has no exit animation to play.
    if (_isCollapsed(_stack[index])) {
      _removeById(id);
      return;
    }
    _dismissing.add(id);
    _entry?.markNeedsBuild();
  }

  bool _isCollapsed(StackedToast toast) {
    final limit = collapseAfter;
    if (limit == null || _expanded) return false;
    final edge = _stack
        .where((other) => other.config.position == toast.config.position)
        .toList();
    return edge.indexOf(toast) < edge.length - limit;
  }

  /// Plays the exit animation on every toast on screen, and empties the queue.
  /// Each card removes itself once its animation finishes; use [dismiss] to cut
  /// them immediately.
  void dismissAll() {
    dismissWhere((_) => true);
  }

  /// Dismisses every toast, showing or queued, that [test] accepts. Returns how
  /// many were asked to go.
  int dismissWhere(bool Function(ToastConfig config) test) {
    // The queue first, so nothing in it is promoted into a freed place.
    final queued = _takeQueued((toast) => test(toast.config));
    final ids = [
      for (final toast in _stack)
        if (test(toast.config)) toast.id,
    ];
    ids.forEach(dismissToast);
    _notify(queued, ToastDismissReason.programmatic);
    return queued.length + ids.length;
  }

  /// Drops every waiting toast, leaving those on screen.
  void clearQueue() =>
      _notify(_takeQueued((_) => true), ToastDismissReason.programmatic);

  /// Plays the exit animation on every toast whose [ToastConfig.group] is
  /// [group], leaving the rest. Returns how many toasts were asked to go.
  int dismissGroup(String group) =>
      dismissWhere((config) => config.group == group);

  /// Removes every toast on screen or queued immediately, without the exit
  /// animation.
  void dismiss() => _remove();

  void _remove() {
    final removed = [..._releaseAll(), ..._takeQueued((_) => true)];
    _teardown();
    _updateCount();
    _notify(removed, ToastDismissReason.programmatic);
  }

  void _teardown() {
    _dismissing.clear();
    _expanded = false;
    _entry
      ?..remove()
      ..dispose();
    _entry = null;
    _host = null;
    if (_listening) {
      _listening = false;
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
  }
}
