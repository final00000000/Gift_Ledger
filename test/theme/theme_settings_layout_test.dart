import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/theme/theme_controller.dart';
import 'package:gift_ledger/widgets/settings/theme_settings_section.dart';
import 'package:provider/provider.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final width in [320.0, 360.0, 390.0, 448.0]) {
      testWidgets('${mode.name} ${width.toInt()}宽主题卡片铺满且三段等宽横排', (tester) async {
        await _mount(tester, width: width, mode: mode);
        _expectFullWidth(tester, width);
        final rects = _optionRects(tester);
        for (final rect in rects) {
          expect(rect.width, closeTo(rects.first.width, 0.01));
          expect(rect.top, closeTo(rects.first.top, 0.01));
          expect(rect.height, greaterThanOrEqualTo(48));
        }
        expect(rects[0].right, lessThanOrEqualTo(rects[1].left));
        expect(rects[1].right, lessThanOrEqualTo(rects[2].left));
        _expectSelectionFill(tester, mode);
        expect(tester.takeException(), isNull);
      }, timeout: const Timeout(Duration(seconds: 55)));
    }

    for (final scenario in [(320.0, 1.5), (360.0, 1.5), (390.0, 1.5), (448.0, 2.0)]) {
      final (width, scale) = scenario;
      testWidgets('${mode.name} ${width.toInt()}宽 $scale倍字使用同轨道纵向选项',
          (tester) async {
        await _mount(tester, width: width, scale: scale, mode: mode);
        _expectFullWidth(tester, width);
        final rects = _optionRects(tester);
        for (final rect in rects) {
          expect(rect.left, closeTo(rects.first.left, 0.01));
          expect(rect.width, closeTo(rects.first.width, 0.01));
          expect(rect.height, greaterThanOrEqualTo(48));
        }
        expect(rects[0].bottom, lessThan(rects[1].top));
        expect(rects[1].bottom, lessThan(rects[2].top));
        for (final label in ['跟随系统', '浅色', '深色']) {
          expect(find.text(label), findsOneWidget);
          final text = tester.widget<Text>(find.text(label));
          expect(text.overflow, isNot(TextOverflow.ellipsis));
        }
        _expectSelectionFill(tester, mode);
        expect(tester.takeException(), isNull);
      }, timeout: const Timeout(Duration(seconds: 55)));
    }
  }

  testWidgets('模式具有单选语义，图标与选中标记随选择同步', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final controller = await _mount(tester);
      for (final mode in ThemeMode.values) {
        await tester.tap(_option(mode));
        await tester.pumpAndSettle();
        expect(controller.mode, mode);
        for (final candidate in ThemeMode.values) {
          final flags = tester.getSemantics(_option(candidate)).flagsCollection;
          expect(flags.isButton, isTrue);
          expect(flags.isInMutuallyExclusiveGroup, isTrue);
          expect(flags.isSelected,
              candidate == mode ? ui.Tristate.isTrue : ui.Tristate.isFalse);
        }
        _expectSelectionFill(tester, mode);
      }
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  }, timeout: const Timeout(Duration(seconds: 55)));

  testWidgets('保存期间禁用所有模式并阻止重复提交', (tester) async {
    final saved = Completer<bool>();
    final writes = <String>[];
    final controller = await _mount(tester, persist: (value) {
      writes.add(value);
      return saved.future;
    });
    await tester.tap(_option(ThemeMode.dark));
    await tester.pump();
    expect(controller.isSaving, isTrue);
    for (final mode in ThemeMode.values) {
      final semantics = tester.widget<Semantics>(_option(mode));
      expect(semantics.properties.enabled, isFalse);
    }
    await tester.tap(_option(ThemeMode.light));
    await tester.pump();
    expect(writes, ['dark']);
    expect(controller.mode, ThemeMode.dark);
    saved.complete(true);
    await tester.pumpAndSettle();
    for (final mode in ThemeMode.values) {
      expect(
          tester.widget<Semantics>(_option(mode)).properties.enabled, isTrue);
    }
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 55)));

  testWidgets('键盘Tab可选择浅色模式并用Enter确认', (tester) async {
    final controller = await _mount(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(controller.mode, ThemeMode.light);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 55)));
}

Finder _option(ThemeMode mode) =>
    find.byKey(ValueKey('theme-mode-${mode.name}'));

List<Rect> _optionRects(WidgetTester tester) =>
    ThemeMode.values.map((mode) => tester.getRect(_option(mode))).toList();

void _expectFullWidth(WidgetTester tester, double width) {
  final card =
      tester.getRect(find.byKey(const ValueKey('theme-settings-section')));
  expect(card.left, 16);
  expect(card.right, width - 16, reason: '与设置页相同的左对齐Column内仍必须铺满，不能随子项内容收缩');
}

void _expectSelectionFill(WidgetTester tester, ThemeMode mode) {
  final palette = AppTheme.colors(tester.element(_option(mode)));
  for (final candidate in ThemeMode.values) {
    final surface = tester.widget<Material>(
      find.byKey(ValueKey('theme-mode-${candidate.name}-surface')),
    );
    expect(
      surface.color,
      candidate == mode ? palette.primary : Colors.transparent,
      reason: '${candidate.name} 选中态必须与当前模式一致',
    );
    expect(
      find.byKey(ValueKey('theme-mode-${candidate.name}-icon')),
      findsOneWidget,
    );
  }
}

Future<ThemeController> _mount(
  WidgetTester tester, {
  double width = 390,
  double scale = 1,
  ThemeMode mode = ThemeMode.system,
  Future<bool> Function(String)? persist,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1200);
  addTearDown(tester.view.reset);
  final controller =
      ThemeController(initialMode: mode, persist: persist ?? (_) async => true);
  addTearDown(controller.dispose);
  await tester.pumpWidget(ChangeNotifierProvider<ThemeController>.value(
    value: controller,
    child: Consumer<ThemeController>(builder: (context, value, _) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: value.mode,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [ThemeSettingsSection()],
            ),
          ),
        ),
      );
    }),
  ));
  await tester.pumpAndSettle();
  return controller;
}
