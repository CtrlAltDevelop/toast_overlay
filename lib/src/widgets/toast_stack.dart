import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../toast_config.dart';
import '../toast_enums.dart';
import '../toast_strings.dart';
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
  });

  final Object id;
  final ToastConfig config;

  /// When set, the card listens to this and redraws alone when it changes,
  /// instead of waiting for the whole stack to rebuild.
  final ValueListenable<ToastConfig>? live;

  /// Bumped to give the card a fresh state, which restarts its entrance and
  /// countdown — how a grouped repeat gets its timer back.
  final int revision;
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
  });

  final List<StackedToast> toasts;

  /// Ids of the toasts that have been asked to play their exit animation.
  final Set<Object> dismissing;

  /// Resolved against the toast's own context, so the strings follow the app's
  /// current locale.
  final ToastStrings Function(BuildContext context) strings;

  /// Called with the id of a toast whose exit animation has finished.
  final void Function(Object id) onDismissed;

  /// Gap between two stacked cards.
  final double spacing;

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

  Widget _edge(ToastPosition position, List<StackedToast> toasts) {
    final isTop = position.isTop;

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
            onDismissed: () => onDismissed(toast.id),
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

    return Positioned(
      top: isTop ? 0 : null,
      bottom: isTop ? null : 0,
      left: 0,
      right: 0,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          top: isTop,
          bottom: !isTop,
          child: Column(mainAxisSize: MainAxisSize.min, children: cards),
        ),
      ),
    );
  }
}
