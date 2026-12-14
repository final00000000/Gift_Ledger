import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/update/update_controller.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/theme/theme_controller.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../update/update_test_helpers.dart';
import 'theme_screen_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final entry in themeScreenFactories().entries) {
      testWidgets('${entry.key} ${mode.name} 窄屏和宽屏正确继承主题', (tester) async {
        // 保留完整布局诊断，避免 takeException 只留下溢出像素数。
        final errorHandler = FlutterError.onError;
        FlutterError.onError = (details) {
          debugPrint(details.toString());
          errorHandler?.call(details);
        };
        addTearDown(() => FlutterError.onError = errorHandler);
        final controller =
            ThemeController(initialMode: mode, persist: (_) async => true);
        final update = FakeUpdateController.idle();
        addTearDown(controller.dispose);
        addTearDown(update.dispose);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 1000);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider<ThemeController>.value(value: controller),
            ChangeNotifierProvider<UpdateController>.value(value: update),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: entry.value(),
          ),
        ));
        await tester.pumpAndSettle();
        _expectTheme(tester, mode, entry.key);
        tester.view.physicalSize = const Size(1280, 1000);
        await tester.pumpAndSettle();
        _expectTheme(tester, mode, entry.key);
        await tester.pumpWidget(const SizedBox.shrink());
      }, timeout: const Timeout(Duration(seconds: 30)));
    }
  }
}

void _expectTheme(WidgetTester tester, ThemeMode mode, String name) {
  expect(tester.takeException(), isNull, reason: '$name 不应出现布局或运行异常');
  final scaffolds = find.byType(Scaffold);
  expect(scaffolds, findsWidgets);
  for (final element in scaffolds.evaluate()) {
    final theme = Theme.of(element);
    expect(theme.brightness,
        mode == ThemeMode.dark ? Brightness.dark : Brightness.light);
    final scaffold = element.widget as Scaffold;
    final background =
        scaffold.backgroundColor ?? theme.scaffoldBackgroundColor;
    expect(background, theme.extension<AppColors>()!.background,
        reason: '$name 的页面底色必须来自当前主题');
  }
}
