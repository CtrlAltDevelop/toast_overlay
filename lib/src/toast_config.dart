import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import 'toast_action.dart';
import 'toast_animation.dart';
import 'toast_enums.dart';

/// An immutable description of one toast.
@immutable
class ToastConfig {
  const ToastConfig({
    required this.status,
    required this.title,
    this.position = ToastPosition.top,
    this.subtitle,
    this.referenceId,
    this.action,
    this.actions = const [],
    this.onTap,
    this.offset = 0,
    this.duration = const Duration(seconds: 3),
    this.dismissible = true,
    this.pauseOnHover = true,
    this.progress,
    this.showTimeBar = false,
    this.count = 1,
    this.animation = ToastAnimation.slideFade,
    this.group,
    this.onDismissed,
    this.swipeHorizontally = false,
    this.leading,
    this.contentBuilder,
    this.pauseWhenBackgrounded = false,
    this.pauseOnLongPress = false,
    this.dedupeKey,
    this.showCloseButton = true,
    this.titleMaxLines = 2,
    this.subtitleMaxLines = 3,
    this.horizontalMargin = 26,
    this.announcement,
    this.persistForScreenReaders = false,
    this.dismissOnTapOutside = false,
  }) : assert(titleMaxLines > 0 && subtitleMaxLines > 0),
       assert(horizontalMargin >= 0),
       assert(
         progress == null || (progress >= 0 && progress <= 1),
         'progress must be between 0 and 1',
       );

  final ToastStatus status;

  /// Falls back to the status default title when empty.
  final String title;

  final ToastPosition position;
  final String? subtitle;

  /// A server-side reference id shown with a copy button, so the user can quote
  /// it to support. Hidden when null or empty.
  final String? referenceId;

  /// An optional button — `Undo`, `Retry` — shown under the text.
  final ToastAction? action;

  /// More buttons, shown after [action] in a wrapping row. Use alone or with
  /// [action]; `Undo` and `View` side by side, say.
  final List<ToastAction> actions;

  /// [action] followed by [actions], in the order they are drawn.
  List<ToastAction> get allActions => [?action, ...actions];

  /// Called when the card itself is tapped. The toast is dismissed after.
  final VoidCallback? onTap;

  /// Distance from the anchored screen edge.
  final double offset;

  /// Auto-dismiss delay. Null keeps the toast up until dismissed manually.
  final Duration? duration;

  /// Whether the toast can be flicked away towards its anchored edge.
  final bool dismissible;

  /// Whether hovering the card pauses the auto-dismiss countdown, so a toast
  /// does not vanish out from under a pointer that is reading it. Desktop and
  /// web only — a touch pointer never generates a hover.
  final bool pauseOnHover;

  /// Determinate progress, 0 to 1, drawn as a thin bar under the content —
  /// `'Uploading…'` at 0.4, pushed towards 1 with [ToastController.updateToast]
  /// as the real work reports in. Null (the default) draws no bar.
  final double? progress;

  /// Draws a thin bar along the top of the card that drains as the
  /// auto-dismiss countdown runs out. Needs a [duration]; ignored without one.
  final bool showTimeBar;

  /// How many identical toasts this card stands for. Set by the controller
  /// when it groups similar toasts; shown as a `×N` badge when above 1.
  final int count;

  /// How the card enters and leaves.
  final ToastAnimation animation;

  /// A label for dismissing related toasts together with
  /// [ToastController.dismissGroup]. Null for an ungrouped toast.
  final String? group;

  /// Called once, after the toast has left the screen. Never called for a toast
  /// that was not shown because no overlay was available. A toast folded into
  /// another by `groupSimilar` reports through the newest one's callback.
  final ValueChanged<ToastDismissReason>? onDismissed;

  /// Also lets the toast be swiped sideways: towards its own side for a corner
  /// anchor, either way for a centred one. Needs [dismissible].
  final bool swipeHorizontally;

  /// Shown in place of the status icon — an avatar, a spinner.
  final Widget? leading;

  /// Builds the card's content in place of the title, subtitle, reference id
  /// and actions, keeping the surface, leading widget and close button. The
  /// [title] is still what gets announced and recorded in history.
  final WidgetBuilder? contentBuilder;

  /// Holds the countdown while the app is hidden or paused, so the toast is
  /// still there on return.
  final bool pauseWhenBackgrounded;

  /// Holds the countdown for as long as the card is long-pressed.
  final bool pauseOnLongPress;

  /// Showing a toast whose key matches one on screen (or queued) replaces that
  /// toast's content in place and restarts its countdown, whatever its text —
  /// one `'sync'` toast rather than one per attempt. Compared with `==`.
  final Object? dedupeKey;

  /// Whether the close button, and the countdown ring around it, are drawn.
  /// Without it a screen reader still gets a dismiss action when [dismissible].
  final bool showCloseButton;

  /// Lines the title may take before it is cut off.
  final int titleMaxLines;

  /// Lines the subtitle may take before it is cut off.
  final int subtitleMaxLines;

  /// Gap between the card and each side of the screen.
  final double horizontalMargin;

  /// What a screen reader says instead of the title and subtitle, for text
  /// that reads badly aloud or content drawn by [contentBuilder].
  final String? announcement;

  /// Keeps the toast up, ignoring [duration], while the platform reports that
  /// assistive navigation is on.
  final bool persistForScreenReaders;

  /// Dismisses the toast when a pointer goes down outside every toast.
  final bool dismissOnTapOutside;

  bool get hasProgress => progress != null;

  bool get hasReferenceId => referenceId != null && referenceId!.isNotEmpty;
  bool get hasSubtitle => subtitle != null && subtitle!.isNotEmpty;

  /// Whether the timer ring around the close button should be drawn.
  bool get isAutoDismissing => duration != null;

  ToastConfig copyWith({
    ToastStatus? status,
    String? title,
    ToastPosition? position,
    String? subtitle,
    String? referenceId,
    ToastAction? action,
    List<ToastAction>? actions,
    VoidCallback? onTap,
    double? offset,
    Duration? duration,
    bool clearDuration = false,
    bool? dismissible,
    bool? pauseOnHover,
    double? progress,
    bool clearProgress = false,
    bool? showTimeBar,
    int? count,
    ToastAnimation? animation,
    String? group,
    ValueChanged<ToastDismissReason>? onDismissed,
    bool? swipeHorizontally,
    Widget? leading,
    WidgetBuilder? contentBuilder,
    bool? pauseWhenBackgrounded,
    bool? pauseOnLongPress,
    Object? dedupeKey,
    bool? showCloseButton,
    int? titleMaxLines,
    int? subtitleMaxLines,
    double? horizontalMargin,
    String? announcement,
    bool? persistForScreenReaders,
    bool? dismissOnTapOutside,
  }) => ToastConfig(
    status: status ?? this.status,
    title: title ?? this.title,
    position: position ?? this.position,
    subtitle: subtitle ?? this.subtitle,
    referenceId: referenceId ?? this.referenceId,
    action: action ?? this.action,
    actions: actions ?? this.actions,
    onTap: onTap ?? this.onTap,
    offset: offset ?? this.offset,
    duration: clearDuration ? null : (duration ?? this.duration),
    dismissible: dismissible ?? this.dismissible,
    pauseOnHover: pauseOnHover ?? this.pauseOnHover,
    progress: clearProgress ? null : (progress ?? this.progress),
    showTimeBar: showTimeBar ?? this.showTimeBar,
    count: count ?? this.count,
    animation: animation ?? this.animation,
    group: group ?? this.group,
    onDismissed: onDismissed ?? this.onDismissed,
    swipeHorizontally: swipeHorizontally ?? this.swipeHorizontally,
    leading: leading ?? this.leading,
    contentBuilder: contentBuilder ?? this.contentBuilder,
    pauseWhenBackgrounded: pauseWhenBackgrounded ?? this.pauseWhenBackgrounded,
    pauseOnLongPress: pauseOnLongPress ?? this.pauseOnLongPress,
    dedupeKey: dedupeKey ?? this.dedupeKey,
    showCloseButton: showCloseButton ?? this.showCloseButton,
    titleMaxLines: titleMaxLines ?? this.titleMaxLines,
    subtitleMaxLines: subtitleMaxLines ?? this.subtitleMaxLines,
    horizontalMargin: horizontalMargin ?? this.horizontalMargin,
    announcement: announcement ?? this.announcement,
    persistForScreenReaders:
        persistForScreenReaders ?? this.persistForScreenReaders,
    dismissOnTapOutside: dismissOnTapOutside ?? this.dismissOnTapOutside,
  );

  @override
  bool operator ==(Object other) =>
      other is ToastConfig &&
      other.status == status &&
      other.title == title &&
      other.position == position &&
      other.subtitle == subtitle &&
      other.referenceId == referenceId &&
      other.action == action &&
      listEquals(other.actions, actions) &&
      other.onTap == onTap &&
      other.offset == offset &&
      other.duration == duration &&
      other.dismissible == dismissible &&
      other.pauseOnHover == pauseOnHover &&
      other.progress == progress &&
      other.showTimeBar == showTimeBar &&
      other.count == count &&
      other.animation == animation &&
      other.group == group &&
      other.onDismissed == onDismissed &&
      other.swipeHorizontally == swipeHorizontally &&
      other.leading == leading &&
      other.contentBuilder == contentBuilder &&
      other.pauseWhenBackgrounded == pauseWhenBackgrounded &&
      other.pauseOnLongPress == pauseOnLongPress &&
      other.dedupeKey == dedupeKey &&
      other.showCloseButton == showCloseButton &&
      other.titleMaxLines == titleMaxLines &&
      other.subtitleMaxLines == subtitleMaxLines &&
      other.horizontalMargin == horizontalMargin &&
      other.announcement == announcement &&
      other.persistForScreenReaders == persistForScreenReaders &&
      other.dismissOnTapOutside == dismissOnTapOutside;

  @override
  int get hashCode => Object.hash(
    status,
    title,
    position,
    subtitle,
    referenceId,
    action,
    Object.hashAll(actions),
    onTap,
    offset,
    duration,
    dismissible,
    pauseOnHover,
    progress,
    showTimeBar,
    count,
    animation,
    group,
    Object.hash(
      onDismissed,
      swipeHorizontally,
      leading,
      contentBuilder,
      pauseWhenBackgrounded,
      pauseOnLongPress,
      dedupeKey,
      showCloseButton,
      titleMaxLines,
      subtitleMaxLines,
      horizontalMargin,
      announcement,
      persistForScreenReaders,
      dismissOnTapOutside,
    ),
  );

  @override
  String toString() =>
      'ToastConfig(${status.shortName}, "$title"'
      '${subtitle == null ? '' : ', "$subtitle"'})';
}
