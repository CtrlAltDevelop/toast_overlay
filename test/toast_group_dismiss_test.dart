import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

ToastConfig _tagged(String title, {String? group}) => ToastConfig(
  status: ToastStatus.info,
  title: title,
  duration: null,
  group: group,
);

void main() {
  testWidgets('dismissGroup removes only toasts tagged with the group', (
    tester,
  ) async {
    final c = await pumpApp(tester, maxStack: 4);
    c.show(_tagged('Upload 1', group: 'uploads'));
    c.show(_tagged('Chat'));
    c.show(_tagged('Upload 2', group: 'uploads'));
    await tester.pump(const Duration(milliseconds: 400));

    final count = c.dismissGroup('uploads');
    await tester.pumpAndSettle();

    expect(count, 2);
    expect(c.visibleCount, 1);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Upload 1'), findsNothing);
  });

  testWidgets('dismissGroup on an unknown group is a no-op', (tester) async {
    final c = await pumpApp(tester, maxStack: 2);
    c.show(_tagged('A', group: 'x'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.dismissGroup('nope'), 0);
    expect(c.visibleCount, 1);
  });

  test('group takes part in equality and copyWith', () {
    expect(_tagged('A', group: 'g') == _tagged('A'), isFalse);
    expect(_tagged('A', group: 'g').copyWith(title: 'B').group, 'g');
  });
}
