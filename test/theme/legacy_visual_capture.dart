import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/screens/add_record_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/update/update_controller.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/theme/theme_controller.dart';
import 'package:gift_ledger/widgets/hero_section.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tool/preview/ledger_fixture.dart';
import '../app_critical_flows_test.dart' as fixtures;
import '../update/update_test_helpers.dart';
import 'theme_screen_fixtures.dart';

// 显式运行截图留证，不参与常规 *_test.dart 发现。
// flutter test --no-pub --concurrency=1 test/theme/legacy_visual_capture.dart
const _fontFamily = 'LegacyPreviewChinese';
const _boundaryKey = ValueKey('legacy-visual-boundary');
late FocusHighlightStrategy _previousFocusHighlightStrategy;
const _pageNames = [
  'dashboard',
  'statistics',
  'record-list',
  'pending-list',
  'add-record',
  'batch-add',
  'template-settings',
  'about-app',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _previousFocusHighlightStrategy = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
    await _loadFonts();
  });
  tearDownAll(() {
    FocusManager.instance.highlightStrategy = _previousFocusHighlightStrategy;
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final name in _pageNames) {
      testWidgets('$name ${mode.name} 390x844 真实页面截图', (tester) async {
        final pages = themeScreenFactories();
        final ledger = LedgerPreviewService();
        final page = name == 'add-record'
            ? AddRecordScreen(
                storageService: fixtures.RecordingAddRecordStorage(),
                editingGift: ledger.gifts.first,
                editingGuest: ledger.contacts.first,
              )
            : pages[name]!();
        await _mount(tester, page, mode);
        if (name == 'batch-add') {
          await _fillBatchRows(tester);
        }
        if (name == 'dashboard') {
          final fades = tester.widgetList<FadeTransition>(find.ancestor(
              of: find.byType(HeroSection),
              matching: find.byType(FadeTransition)));
          expect(fades, isNotEmpty);
          expect(fades.every((fade) => fade.opacity.value == 1), isTrue,
              reason: '首页金额区域必须完成真实入场动画后才能截图');
        }
        await _saveImage(tester, mode.name, name);
        await tester.pumpWidget(const SizedBox.shrink());
      },
          variant: TargetPlatformVariant.only(TargetPlatform.android),
          timeout: const Timeout(Duration(seconds: 55)));
    }
  }

  for (final mode in ThemeMode.values) {
    testWidgets('设置页 ${mode.name} 真实选择与截图', (tester) async {
      // 系统设置用深色环境，证明自动模式解析后的实际显示。
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final initialMode =
          mode == ThemeMode.system ? ThemeMode.light : ThemeMode.system;
      final controller = await _mount(
          tester, themeScreenFactories()['settings']!(), initialMode);
      final choice = find.byKey(ValueKey('theme-mode-${mode.name}'));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(controller.mode, mode);
      expect(tester.widget<Semantics>(choice).properties.selected, isTrue);
      final brightness = Theme.of(tester.element(choice)).brightness;
      expect(brightness,
          mode == ThemeMode.light ? Brightness.light : Brightness.dark);
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await _saveImage(tester, brightness.name, 'settings-${mode.name}');
      await tester.pumpWidget(const SizedBox.shrink());
    },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
        timeout: const Timeout(Duration(seconds: 55)));
  }
}

Future<void> _loadFonts() async {
  final fontPath =
      Platform.environment['LEDGER_VISUAL_FONT'] ?? 'C:/Windows/Fonts/msyh.ttc';
  final font = File(fontPath);
  if (!font.existsSync()) {
    throw StateError('请通过 LEDGER_VISUAL_FONT 指定可用的中文 TTF/TTC 字体');
  }
  final chinese = FontLoader(_fontFamily)
    ..addFont(font.readAsBytes().then(ByteData.sublistView));
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await Future.wait([chinese.load(), icons.load()]);
}

ThemeData _withChineseFont(ThemeData theme) => theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: _fontFamily),
      primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: _fontFamily),
      appBarTheme: theme.appBarTheme.copyWith(
        titleTextStyle:
            theme.appBarTheme.titleTextStyle?.copyWith(fontFamily: _fontFamily),
        toolbarTextStyle: theme.appBarTheme.toolbarTextStyle
            ?.copyWith(fontFamily: _fontFamily),
      ),
      chipTheme: theme.chipTheme.copyWith(
        labelStyle:
            theme.chipTheme.labelStyle?.copyWith(fontFamily: _fontFamily),
        secondaryLabelStyle: theme.chipTheme.secondaryLabelStyle
            ?.copyWith(fontFamily: _fontFamily),
      ),
    );

Future<ThemeController> _mount(
    WidgetTester tester, Widget page, ThemeMode mode) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller =
      ThemeController(initialMode: mode, persist: (_) async => true);
  final update = FakeUpdateController.idle();
  addTearDown(controller.dispose);
  addTearDown(update.dispose);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeController>.value(value: controller),
      ChangeNotifierProvider<UpdateController>.value(value: update),
    ],
    child: RepaintBoundary(
      key: _boundaryKey,
      child: Consumer<ThemeController>(
        builder: (context, controller, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withChineseFont(AppTheme.lightTheme),
          darkTheme: _withChineseFont(AppTheme.darkTheme),
          themeMode: controller.mode,
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: page,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '真实页面截图前不能存在布局异常');
  return controller;
}

Future<void> _fillBatchRows(WidgetTester tester) async {
  final fields = find.byType(TextField);
  final entries = ['林知秋', '1000', '陈予安', '800', '许清禾', '600'];
  for (var index = 0; index < entries.length; index++) {
    await tester.enterText(fields.at(index), entries[index]);
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Future<void> _saveImage(WidgetTester tester, String mode, String name) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final images = tester
      .widgetList<Image>(find.byType(Image))
      .map((image) => image.image)
      .toList();
  if (images.isNotEmpty) {
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final image in images) {
        await precacheImage(image, context).timeout(const Duration(seconds: 5));
      }
    });
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull, reason: '$name 截图不能掩盖布局或加载异常');
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('截图编码失败：$name');
      final root = Platform.environment['LEGACY_CAPTURE_DIR'] ??
          'build/dark-mode-visual/legacy';
      final output = File('$root/$mode/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}
