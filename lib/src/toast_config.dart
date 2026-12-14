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
  }) : assert(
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
      other.group == group;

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
  );

  @override
  String toString() =>
      'ToastConfig(${status.shortName}, "$title"'
      '${subtitle == null ? '' : ', "$subtitle"'})';
}
