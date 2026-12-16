import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/brand_splash_overlay.dart';

void main() {
  testWidgets('开屏文字使用主题字体而非 MaterialApp 回退等宽字体', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const BrandSplashOverlay(child: SizedBox.shrink()),
    ));

    for (final label in ['随礼记', '人情往来 · 心意相传']) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      final context = tester.element(finder);
      final text = tester.widget<Text>(finder);
      final style = DefaultTextStyle.of(context).style.merge(text.style);
      expect(style.fontFamily, isNot('monospace'));
      expect(style.decoration, TextDecoration.none);
    }

    // 开屏文字必须处于 Material 文字上下文中，避免落到 WidgetsApp 的红色错误回退样式。
    expect(
      find.ancestor(
        of: find.text('随礼记'),
        matching: find.byType(Material),
      ),
      findsWidgets,
    );
  });

  testWidgets('开屏背景跟随系统亮度并与原生启动页衔接', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: const BrandSplashOverlay(child: SizedBox.shrink()),
    ));

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.color == AppColors.dark.background,
      ),
      findsOneWidget,
    );
    final logo = tester.widget<Image>(find.byType(Image));
    expect(
      (logo.image as AssetImage).assetName,
      'assets/splash/logo.png',
    );
  });
}
