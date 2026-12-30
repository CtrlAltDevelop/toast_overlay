import 'package:material_ui/material_ui.dart';

import '../toast_config.dart';
import '../toast_enums.dart';
import '../toast_strings.dart';
import '../toast_theme.dart';
import 'toast_close_button.dart';
import 'toast_content.dart';
import 'toast_leading_icon.dart';
import 'toast_time_bar.dart';

/// The animated toast card: the surface, its glow backdrop, the leading icon
/// and the text content.
class ToastCard extends StatelessWidget {
  const ToastCard({
    super.key,
    required this.config,
    required this.strings,
    required this.animation,
    required this.onDismiss,
    this.onTap,
    this.onActionDismiss,
    this.timerAnimation,
    this.margin = const EdgeInsets.symmetric(horizontal: 26),
  });

  final ToastConfig config;
  final ToastStrings strings;
  final Animation<double> animation;
  final Animation<double>? timerAnimation;
  final VoidCallback onDismiss;

  /// Called when the card body is tapped. Null leaves the body inert, so only
  /// the close and copy buttons react to a tap.
  final VoidCallback? onTap;

  /// Called instead of [onDismiss] when an action button dismisses the toast.
  final VoidCallback? onActionDismiss;

  final EdgeInsets margin;

  Widget _announced(Widget content) => config.announcement == null
      ? content
      : Semantics(
          container: true,
          liveRegion: true,
          label: config.announcement,
          child: content,
        );

  @override
  Widget build(BuildContext context) {
    final theme = ToastTheme.of(context);
    final isTop = config.position.isTop;
    final isBottom = !isTop && config.position != ToastPosition.center;

    final Widget card = Container(
      margin: margin.copyWith(
        top: isTop ? config.offset : 0,
        bottom: isBottom ? config.offset : 0,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: theme.surface,
        shape: theme.resolvedCardShape,
        shadows: theme.shadows,
      ),
      child: Stack(
        children: [
          if (theme.glowBuilder != null)
            Positioned.fill(child: theme.glowBuilder!(context, config.status)),
          Padding(
            // The right inset keeps the text clear of the close button, which
            // is laid out on top of the card rather than in this row.
            padding: EdgeInsetsDirectional.fromSTEB(
              10,
              10,
              config.showCloseButton ? 38 : 10,
              10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                config.leading ?? ToastLeadingIcon(status: config.status),
                const SizedBox(width: 10),
                Expanded(
                  child: config.contentBuilder != null
                      ? _announced(Builder(builder: config.contentBuilder!))
                      : ToastContent(
                          config: config,
                          strings: strings,
                          onActionPressed: onActionDismiss ?? onDismiss,
                        ),
                ),
              ],
            ),
          ),
          // Overlaid, so its 48dp tap target costs the card no height.
          if (config.showCloseButton)
            PositionedDirectional(
              top: 0,
              end: 0,
              child: ToastCloseButton(
                timerAnimation: timerAnimation,
                onDismiss: onDismiss,
                semanticsLabel: strings.closeLabel,
              ),
            ),
          if (config.showTimeBar && timerAnimation != null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: ToastTimeBar(
                timer: timerAnimation!,
                color: theme.colorsFor(config.status).foreground,
              ),
            ),
          if (config.hasProgress)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _ToastProgressBar(
                value: config.progress!,
                color: theme.colorsFor(config.status).foreground,
              ),
            ),
        ],
      ),
    );

    // Wrapped rather than laid behind the content: the close and copy buttons
    // are descendants, so they win the gesture arena and keep working.
    final tappable = onTap == null
        ? card
        : GestureDetector(
            behavior: HitTestBehavior.deferToChild,
            onTap: onTap,
            child: card,
          );

    return config.animation.build(
      context,
      animation,
      config.position,
      theme.maxWidth == double.infinity
          ? tappable
          : Align(
              alignment: config.position.alignment,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: theme.maxWidth),
                child: tappable,
              ),
            ),
    );
  }
}

/// The thin determinate bar drawn along the bottom edge for
/// [ToastConfig.progress].
class _ToastProgressBar extends StatelessWidget {
  const _ToastProgressBar({required this.value, required this.color});

  final double value;
  final Color color;

  static const double _height = 3;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: Semantics(
        value: '${(value * 100).round()}%',
        child: LinearProgressIndicator(
          value: value,
          minHeight: _height,
          color: color,
          backgroundColor: color.withValues(alpha: 0.15),
        ),
      ),
    );
  }
}
