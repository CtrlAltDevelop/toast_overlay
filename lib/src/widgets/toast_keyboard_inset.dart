import 'package:flutter/widgets.dart';

import '../toast_enums.dart';

/// Lifts a bottom or centred toast above the on-screen keyboard, which would
/// otherwise cover it: the root overlay is not resized by it.
class ToastKeyboardInset extends StatelessWidget {
  const ToastKeyboardInset({
    super.key,
    required this.position,
    required this.child,
  });

  final ToastPosition position;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: position.isTop ? 0 : MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: child,
  );
}
