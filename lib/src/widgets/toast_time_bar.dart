import 'package:material_ui/material_ui.dart';

/// A thin bar that drains from full to empty as [timer] runs 0 to 1.
class ToastTimeBar extends StatelessWidget {
  const ToastTimeBar({super.key, required this.timer, required this.color});

  final Animation<double> timer;
  final Color color;

  static const double height = 2;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        height: height,
        child: AnimatedBuilder(
          animation: timer,
          builder: (context, _) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: (1 - timer.value).clamp(0.0, 1.0),
              child: ColoredBox(
                color: color.withValues(alpha: 0.6),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
