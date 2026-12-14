import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/theme/theme_system_ui.dart';

void main() {
  testWidgets('全局主题同步不覆盖当前路由按背景定义的系统栏图标', (tester) async {
    final calls = <Map<dynamic, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setSystemUIOverlayStyle') {
          calls.add(call.arguments as Map<dynamic, dynamic>);
        }
        return null;
      },
    );
    const nativeAppearance = MethodChannel('gift_ledger/appearance');
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeAppearance, (_) async => null);
    addTearDown(() {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(nativeAppearance, null);
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      builder: (context, child) =>
          ThemeSystemUi(mode: ThemeMode.system, child: child!),
      home: const AnnotatedRegion<SystemUiOverlayStyle>(
        // 模拟深色页面上仍使用浅色标题区的路由。
        value: SystemUiOverlayStyle(
          statusBarColor: Color(0xFFFFB4AB),
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFF171412),
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(body: SizedBox.expand()),
      ),
    ));
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(calls, isNotEmpty);
    expect(calls.last['statusBarIconBrightness'], 'Brightness.dark');
    expect(calls.last['systemNavigationBarIconBrightness'], 'Brightness.light');
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
