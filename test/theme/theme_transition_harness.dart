import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';

Future<void> mountThemedSurface(
  WidgetTester tester,
  WidgetBuilder home, {
  double width = 320,
  Brightness initial = Brightness.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.platformBrightnessTestValue = initial;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: ThemeMode.system,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(width == 320 ? 1.5 : 1),
      ),
      child: child!,
    ),
    home: Builder(builder: (context) => Scaffold(body: home(context))),
  ));
  await tester.pumpAndSettle();
}

Future<void> changeSystemTheme(WidgetTester tester, Brightness value) async {
  tester.platformDispatcher.platformBrightnessTestValue = value;
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void expectSheetSurface(WidgetTester tester, Brightness brightness) {
  final surface = tester
      .widgetList<Material>(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Material),
      ))
      .first;
  expect(
      surface.color,
      brightness == Brightness.dark
          ? AppColors.dark.surface
          : AppColors.light.surface);
}
