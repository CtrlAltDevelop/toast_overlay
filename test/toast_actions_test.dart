import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

import 'support/pump_app.dart';

ToastConfig _withActions(List<ToastAction> actions, {ToastAction? action}) =>
    ToastConfig(
      status: ToastStatus.info,
      title: 'Archived',
      duration: null,
      action: action,
      actions: actions,
    );

void main() {
  testWidgets('every action renders as its own button', (tester) async {
    final c = await pumpApp(tester);
    c.show(
      _withActions([
        ToastAction(label: 'Undo', onPressed: () {}),
        ToastAction(label: 'View', onPressed: () {}),
      ]),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
  });

  testWidgets('pressing one action runs only its callback', (tester) async {
    final c = await pumpApp(tester);
    final pressed = <String>[];
    c.show(
      _withActions([
        ToastAction(label: 'Undo', onPressed: () => pressed.add('undo')),
        ToastAction(label: 'View', onPressed: () => pressed.add('view')),
      ]),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(pressed, ['view']);
    expect(c.visibleCount, 0);
  });

  testWidgets('the single action still shows, ahead of actions', (
    tester,
  ) async {
    final c = await pumpApp(tester);
    c.show(
      _withActions([
        ToastAction(label: 'View', onPressed: () {}),
      ], action: ToastAction(label: 'Undo', onPressed: () {})),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final undo = tester.getTopLeft(find.text('Undo')).dx;
    final view = tester.getTopLeft(find.text('View')).dx;
    expect(undo, lessThan(view));
  });

  test('actions take part in equality and copyWith', () {
    final a = ToastAction(label: 'A', onPressed: () {});
    expect(_withActions([a]), _withActions([a]));
    expect(_withActions([a]) == _withActions(const []), isFalse);
    expect(_withActions([a]).copyWith(title: 'x').actions, [a]);
  });
}
