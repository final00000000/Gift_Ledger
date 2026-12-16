import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/theme/theme_controller.dart';
import 'package:gift_ledger/theme/theme_data.dart';
import 'package:gift_ledger/theme/theme_system_ui.dart';
import 'package:gift_ledger/widgets/settings/theme_settings_section.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('系统亮暗自动响应，手动覆盖后忽略系统变化，切回系统恢复跟随', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final controller = ThemeController(persist: (_) async => true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
    await tester.tap(find.byKey(const ValueKey('theme-mode-light')));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-mode-dark')));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
    await tester.tap(find.byKey(const ValueKey('theme-mode-system')));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('切换主题保持已打开路由和未提交表单', (tester) async {
    final controller = ThemeController(persist: (_) async => true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await tester.tap(find.text('打开表单'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '尚未保存的随礼备注');
    final route = ModalRoute.of(tester.element(find.byType(TextField)));
    await controller.setMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(find.text('尚未保存的随礼备注'), findsOneWidget);
    expect(ModalRoute.of(tester.element(find.byType(TextField))), same(route));
    expect(Theme.of(tester.element(find.byType(TextField))).brightness,
        Brightness.dark);
  });

  testWidgets('设置保存失败提供反馈并恢复选择', (tester) async {
    final controller = ThemeController(persist: (_) async => false);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await tester.tap(find.byKey(const ValueKey('theme-mode-dark')));
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.system);
    expect(find.text('主题设置保存失败，请重试'), findsOneWidget);
    expect(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('theme-mode-system')))
            .properties
            .selected,
        isTrue);
  });

  testWidgets('系统栏和原生窗口接收当前亮度且保留跟随系统语义', (tester) async {
    final calls = <MethodCall>[];
    const channel = MethodChannel('gift_ledger/appearance');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => calls.add(call));
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final controller = ThemeController(persist: (_) async => true);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller, nativeUi: true));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'setThemeMode');
    expect(calls.last.arguments, {'mode': 'system', 'dark': true});
    await controller.setMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(calls.last.arguments, {'mode': 'light', 'dark': false});
    final dark = themeOverlayStyle(Brightness.dark);
    expect(dark.statusBarIconBrightness, Brightness.light);
    expect(dark.systemNavigationBarIconBrightness, Brightness.light);
    expect(dark.systemNavigationBarColor, AppColors.dark.background);
    expect(themeOverlayStyle(Brightness.light).statusBarIconBrightness,
        Brightness.dark);
  });

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    test('${theme.brightness.name} 常用文字与背景对比达到4.5:1', () {
      final palette = theme.extension<AppColors>()!;
      for (final background in [
        palette.background,
        palette.surface,
        palette.surfaceVariant,
      ]) {
        for (final foreground in [
          palette.textPrimary,
          palette.textSecondary,
          palette.primary,
          palette.accent,
          palette.success,
          palette.warning,
          palette.error,
        ]) {
          expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5),
              reason: '$foreground on $background');
        }
      }
      expect(_contrast(theme.colorScheme.onPrimary, palette.primary),
          greaterThanOrEqualTo(4.5));
    });
  }

  test('dark 使用显式暖色配色并关闭 surfaceTint', () {
    final scheme = AppTheme.darkTheme.colorScheme;
    expect(scheme.primary, AppColors.dark.primary);
    expect(scheme.surfaceTint, Colors.transparent);
    expect(_contrast(scheme.onSecondary, scheme.secondary),
        greaterThanOrEqualTo(4.5));
    expect(_contrast(scheme.onError, scheme.error), greaterThanOrEqualTo(4.5));
  });
}

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return first > second
      ? (first + 0.05) / (second + 0.05)
      : (second + 0.05) / (first + 0.05);
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(ThemeSettingsSection))).brightness;

Widget _app(ThemeController controller, {bool nativeUi = false}) =>
    ChangeNotifierProvider<ThemeController>.value(
      value: controller,
      child: Consumer<ThemeController>(builder: (context, value, _) {
        return MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: value.mode,
          builder: nativeUi
              ? (context, child) =>
                  ThemeSystemUi(mode: value.mode, child: child!)
              : null,
          home: Scaffold(body: Builder(builder: (context) {
            return Column(children: [
              const ThemeSettingsSection(),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: TextField()),
                )),
                child: const Text('打开表单'),
              ),
            ]);
          })),
        );
      }),
    );
