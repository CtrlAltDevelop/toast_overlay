import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../toast_config.dart';
import '../toast_enums.dart';
import '../toast_strings.dart';
import '../toast_theme.dart';
import 'toast_keyboard_inset.dart';
import 'toast_overlay_entry.dart';

/// One toast in a [ToastStack], identified so the column can keep each card's
/// state while its neighbours come and go.
@immutable
class StackedToast {
  const StackedToast({
    required this.id,
    required this.config,
    this.live,
    this.revision = 0,
    this.restarts = 0,
  });

  final Object id;
  final ToastConfig config;

  /// When set, the card listens to this and redraws alone when it changes,
  /// instead of waiting for the whole stack to rebuild.
  final ValueListenable<ToastConfig>? live;

  /// Bumped to give the card a fresh state, which restarts its entrance and
  /// countdown — how a grouped repeat gets its timer back.
  final int revision;

  /// Bumped to start the countdown again without replacing the card.
  final int restarts;
}

/// Lays several toasts out as a column against the top and bottom edges.
///
/// The controller keeps a single overlay entry building this, so the toasts
/// share one layout and push each other along as they are added and removed.
class ToastStack extends StatelessWidget {
  const ToastStack({
    super.key,
    required this.toasts,
    required this.strings,
    required this.onDismissed,
    this.dismissing = const {},
    this.spacing = 8,
    this.collapseAfter,
    this.onExpand,
    this.onDismissStarted,
    this.paused = const {},
  });

  final List<StackedToast> toasts;

  /// Ids of the toasts whose countdown the app is holding.
  final Set<Object> paused;

  /// Ids of the toasts that have been asked to play their exit animation.
  final Set<Object> dismissing;

  /// Resolved against the toast's own context, so the strings follow the app's
  /// current locale.
  final ToastStrings Function(BuildContext context) strings;

  /// Called with the id of a toast whose exit animation has finished.
  final void Function(Object id) onDismissed;

  /// Called with the id and reason when a toast begins to leave.
  final void Function(Object id, ToastDismissReason reason)? onDismissStarted;

  /// Gap between two stacked cards.
  final double spacing;

  /// Toasts per edge shown before the rest collapse into a `+N more` chip.
  /// Null shows them all.
  final int? collapseAfter;

  /// Called when the `+N more` chip is tapped.
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    // One pass to group by edge, instead of one filter per position.
    final byPosition = <ToastPosition, List<StackedToast>>{};
    for (final toast in toasts) {
      (byPosition[toast.config.position] ??= []).add(toast);
    }
    return Stack(
      children: [
        // Always one child per edge, so a card keeps its state when the other
        // edge gains or loses toasts.
        for (final position in ToastPosition.values)
          _edge(position, byPosition[position] ?? const []),
      ],
    );
  }

  Widget _edge(ToastPosition position, List<StackedToast> all) {
    final isTop = position.isTop;
    final limit = collapseAfter;
    final hidden = limit == null || all.length <= limit
        ? 0
        : all.length - limit;
    // Oldest first, so the hidden ones are the oldest.
    final toasts = hidden == 0 ? all : all.sublist(hidden);

    // The card carries the distance from the edge in its own margin, so only
    // the toast nearest the edge keeps its offset; the rest just get [spacing].
    final cards = <Widget>[];
    for (var i = 0; i < toasts.length; i++) {
      final toast = toasts[i];
      final isNearestEdge = isTop ? i == 0 : i == toasts.length - 1;
      if (cards.isNotEmpty) cards.add(SizedBox(height: spacing));
      final dismissRequested = dismissing.contains(toast.id);
      Widget entry(BuildContext context, ToastConfig config) =>
          ToastOverlayEntry.stacked(
            config: isNearestEdge ? config : config.copyWith(offset: 0),
            strings: strings(context),
            dismissRequested: dismissRequested,
            paused: paused.contains(toast.id),
            countdownRestarts: toast.restarts,
            onDismissed: () => onDismissed(toast.id),
            onDismissStarted: (reason) =>
                onDismissStarted?.call(toast.id, reason),
          );
      final live = toast.live;
      cards.add(
        Builder(
          key: ValueKey((toast.id, toast.revision)),
          builder: (context) => live == null
              ? entry(context, toast.config)
              : ValueListenableBuilder<ToastConfig>(
                  valueListenable: live,
                  builder: (context, config, _) => entry(context, config),
                ),
        ),
      );
    }

    if (hidden > 0) {
      final chip = Builder(
        builder: (context) => _MoreChip(
          label: strings(context).moreLabel(hidden),
          onTap: onExpand,
        ),
      );
      // Beyond the newest card, away from the edge.
      isTop
          ? cards.addAll([SizedBox(height: spacing), chip])
          : cards.insertAll(0, [chip, SizedBox(height: spacing)]);
    }

    final column = Material(
      color: Colors.transparent,
      child: SafeArea(
        top: isTop,
        bottom: !isTop,
        child: Column(mainAxisSize: MainAxisSize.min, children: cards),
      ),
    );
    // Center does not hit-test itself, so the app around the card stays usable.
    if (position == ToastPosition.center) {
      return Positioned.fill(
        child: ToastKeyboardInset(
          position: position,
          child: Center(child: column),
        ),
      );
    }
    return Positioned(
      top: isTop ? 0 : null,
      bottom: isTop ? null : 0,
      left: 0,
      right: 0,
      child: ToastKeyboardInset(position: position, child: column),
    );
  }
}

/// The `+N more` chip of a collapsed stack.
class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = ToastTheme.of(context);
    // Part of the toasts: tapping it is not a tap outside them.
    return TapRegion(
      groupId: ToastOverlayEntry,
      child: ActionChip(
        label: Text(label),
        onPressed: onTap,
        backgroundColor: theme.surface,
        side: BorderSide(color: theme.borderColor),
        labelStyle: theme.resolvedSubtitleStyle(Theme.of(context).textTheme),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
