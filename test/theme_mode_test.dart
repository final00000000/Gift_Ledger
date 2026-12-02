import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/screens/settings_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/theme_preference.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'update/update_test_helpers.dart';

void main() {
  testWidgets('主题选择即时生效，重启保留，跟随系统响应亮度变化', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final config = ConfigService();
    await config.init();
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    dispatcher.platformBrightnessTestValue = Brightness.light;

    Future<void> openSettings() async {
      await tester.pumpWidget(
          buildSettingsTestApp(updateController: FakeUpdateController.idle()));
      await tester.pumpAndSettle();
    }

    Future<void> choose(String mode) async {
      await tester.tap(find.text('主题模式'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, mode).last);
      await tester.pumpAndSettle();
    }

    Brightness brightness() =>
        Theme.of(tester.element(find.byType(SettingsScreen))).brightness;
    await openSettings();
    expect(find.text('跟随系统'), findsOneWidget);
    expect(brightness(), Brightness.light);
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);

    await choose('浅色');
    expect(brightness(), Brightness.light);
    await choose('深色');
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);

    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(prefs.getString('theme_mode'), 'dark');
    await tester.pumpWidget(const SizedBox.shrink());
    await openSettings();
    expect(find.text('深色'), findsOneWidget);
    expect(brightness(), Brightness.dark);

    await choose('跟随系统');
    expect(ThemePreference(config).mode, ThemeMode.system);
    expect(brightness(), Brightness.light);
  });

  test('正文、辅助文字、金额与主按钮在两种主题下均有足够对比度', () {
    double contrast(Color a, Color b) {
      final luminance = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (luminance.last + .05) / (luminance.first + .05);
    }

    for (final colors in [LedgerPalette.light, LedgerPalette.dark]) {
      for (final background in [colors.paper, colors.surface, colors.inset]) {
        for (final foreground in [
          colors.ink,
          colors.muted,
          colors.red,
          colors.green
        ]) {
          expect(contrast(foreground, background), greaterThanOrEqualTo(4.5));
        }
      }
      expect(contrast(colors.onRed, colors.red), greaterThanOrEqualTo(4.5));
    }
  });
}
