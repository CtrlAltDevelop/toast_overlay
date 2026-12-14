import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toast_overlay/toast_overlay.dart';

void main() {
  test('every preset colours every status, light and dark', () {
    for (final preset in ToastThemePreset.values) {
      for (final brightness in Brightness.values) {
        final theme = ToastTheme.preset(preset, brightness);
        expect(theme.statusColors.keys, containsAll(ToastStatus.values));
      }
    }
  });

  test('light and dark presets differ', () {
    for (final preset in ToastThemePreset.values) {
      expect(
        ToastTheme.preset(preset, Brightness.light).surface,
        isNot(ToastTheme.preset(preset, Brightness.dark).surface),
      );
    }
  });

  test('presets have their own character', () {
    final material = ToastTheme.preset(ToastThemePreset.material);
    final ios = ToastTheme.preset(ToastThemePreset.ios);
    final minimal = ToastTheme.preset(ToastThemePreset.minimal);
    expect(ios.cardRadius, isNot(material.cardRadius));
    expect(minimal.shadows, isEmpty);
    expect(material.shadows, isNotEmpty);
    expect(minimal.cardRadius, isNot(ios.cardRadius));
  });

  test('ToastTheme.light and dark are the material preset', () {
    expect(
      ToastTheme.light.surface,
      ToastTheme.preset(ToastThemePreset.material).surface,
    );
    expect(
      ToastTheme.dark.surface,
      ToastTheme.preset(ToastThemePreset.material, Brightness.dark).surface,
    );
  });

  testWidgets('a preset registered as an extension is picked up', (
    tester,
  ) async {
    late ToastTheme resolved;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          extensions: [ToastTheme.preset(ToastThemePreset.minimal)],
        ),
        home: Builder(
          builder: (context) {
            resolved = ToastTheme.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(resolved.shadows, isEmpty);
  });
}
