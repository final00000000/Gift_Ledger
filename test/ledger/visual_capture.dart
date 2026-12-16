import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/screens/backup_restore_screen.dart';
import 'package:gift_ledger/screens/contact_detail_screen.dart';
import 'package:gift_ledger/screens/contacts_screen.dart';
import 'package:gift_ledger/screens/event_book_detail_screen.dart';
import 'package:gift_ledger/screens/event_reconciliation_screen.dart';
import 'package:gift_ledger/screens/paste_import_screen.dart';
import 'package:gift_ledger/screens/record_attachments_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../tool/preview/ledger_fixture.dart';

// 手动运行，不参与常规 *_test.dart 发现；仅捕获真实生产页面。
// flutter test --no-pub --concurrency=1 test/ledger/visual_capture.dart
const _fontFamily = 'LedgerPreviewChinese';
const _boundaryKey = ValueKey('ledger-visual-boundary');
late FocusHighlightStrategy _previousFocusHighlightStrategy;
late ReceiptPreviewStore _receipts;
late ThemeData _captureTheme;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    _previousFocusHighlightStrategy = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    final mode = Platform.environment['LEDGER_VISUAL_THEME'] ?? 'light';
    _captureTheme = switch (mode) {
      'light' => AppTheme.lightTheme,
      'dark' => AppTheme.darkTheme,
      _ => throw ArgumentError('LEDGER_VISUAL_THEME 仅支持 light 或 dark'),
    };
    await initializeDateFormatting('zh_CN');
    final fontPath = Platform.environment['LEDGER_VISUAL_FONT'] ??
        'C:/Windows/Fonts/msyh.ttc';
    final font = File(fontPath);
    if (!font.existsSync()) {
      throw StateError('请通过 LEDGER_VISUAL_FONT 指定可用的中文 TTF/TTC 字体');
    }
    final chinese = FontLoader(_fontFamily)
      ..addFont(
          font.readAsBytes().then((bytes) => ByteData.sublistView(bytes)));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([chinese.load(), icons.load()]);
    _receipts = await createPreviewReceipts(_fontFamily);
  });
  tearDownAll(() {
    FocusManager.instance.highlightStrategy = _previousFocusHighlightStrategy;
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final size in [
    const Size(390, 844),
    const Size(320, 844),
    const Size(1280, 900),
  ]) {
    final suffix = size.width.toInt().toString();
    final scale = size.width == 320 ? 1.5 : 1.0;
    testWidgets('真实页面截图 ${suffix}dp ${scale}x', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = LedgerPreviewService();
      await _capturePage(
          tester, ContactsScreen(service: service), 'contacts-$suffix', scale);
      await _capturePage(
          tester,
          ContactDetailScreen(
              contact: service.contacts.first, service: service),
          'contact-detail-$suffix',
          scale);
      await _capturePage(
          tester,
          EventBookDetailScreen(eventBook: service.book, service: service),
          'event-book-$suffix',
          scale);
      await _capturePage(
          tester,
          EventReconciliationScreen(eventBook: service.book, service: service),
          'reconciliation-$suffix',
          scale);
      await _mount(
          tester,
          PasteImportScreen(
            eventBook: service.book,
            initialPaymentMethod: 'wechat',
            onSubmit: (_) async => throw StateError('截图不提交名单'),
          ),
          scale);
      await tester.enterText(find.byKey(const ValueKey('paste-source')),
          '林知秋 1000\n陈予安 800\n许清禾 600\n沈一舟 500');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await _saveImage(tester, 'paste-input-$suffix');
      await tester.ensureVisible(find.text('核对名单'));
      await tester.tap(find.text('核对名单'));
      await tester.pumpAndSettle();
      await _saveImage(tester, 'paste-preview-$suffix');
      await _capturePage(
          tester,
          BackupRestoreScreen(
              service: BackupPreviewService(service.backupPlan)),
          'restore-empty-$suffix',
          scale);
      final backup =
          BackupPreviewService(service.backupPlan, allowSimulatedApply: true);
      await _capturePage(
          tester,
          BackupRestoreScreen(
            service: backup,
            initialBytes: Uint8List(0),
          ),
          'restore-preview-$suffix',
          scale);
      await _reveal(tester, find.byKey(const ValueKey('backup-apply')));
      await tester.tap(find.byKey(const ValueKey('backup-apply')));
      await tester.pumpAndSettle();
      expect(backup.simulatedWrites, 1);
      await _saveImage(tester, 'restore-success-$suffix');
      await _capturePage(
          tester,
          RecordAttachmentsScreen(
              giftId: 1, service: service, attachmentStore: _receipts),
          'attachments-empty-$suffix',
          scale);
      await _capturePage(
          tester,
          RecordAttachmentsScreen(
              giftId: 1,
              service: LedgerPreviewService(receiptIds: _receipts.ids),
              attachmentStore: _receipts),
          'attachments-filled-$suffix',
          scale);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
        timeout: const Timeout(Duration(seconds: 55)));
  }
}

Future<void> _capturePage(
    WidgetTester tester, Widget page, String name, double scale) async {
  await _mount(tester, page, scale);
  await _saveImage(tester, name);
}

Future<void> _mount(WidgetTester tester, Widget page, double scale) async {
  // 相邻场景可能是同一 Screen 类；先卸载，避免继承前一个场景的控制器和状态。
  await tester.pumpWidget(const SizedBox.shrink());
  final theme = _captureTheme;
  await tester.pumpWidget(RepaintBoundary(
    key: _boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: _fontFamily),
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: _fontFamily),
        appBarTheme: theme.appBarTheme.copyWith(
          titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
            fontFamily: _fontFamily,
          ),
          toolbarTextStyle: theme.appBarTheme.toolbarTextStyle?.copyWith(
            fontFamily: _fontFamily,
          ),
        ),
        chipTheme: theme.chipTheme.copyWith(
          labelStyle: theme.chipTheme.labelStyle?.copyWith(
            fontFamily: _fontFamily,
          ),
          secondaryLabelStyle: theme.chipTheme.secondaryLabelStyle?.copyWith(
            fontFamily: _fontFamily,
          ),
        ),
      ),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: page,
    ),
  ));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: '截图之前先检查生产页面布局');
}

Future<void> _saveImage(WidgetTester tester, String name) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  // 图片解码不总会立即安排帧，显式等待真实 ImageProvider 后再截取。
  final imageProviders = tester
      .widgetList<Image>(find.byType(Image))
      .map((image) => image.image)
      .toList();
  if (imageProviders.isNotEmpty) {
    final context = tester.element(find.byType(MaterialApp));
    await tester.runAsync(() async {
      for (final provider in imageProviders) {
        await precacheImage(provider, context)
            .timeout(const Duration(seconds: 5));
      }
    });
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull, reason: '$name 页面不能带溢出错误截图');
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(
        pixelRatio: tester.view.physicalSize.width >= 1000 ? 1 : 2);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('截图编码失败：$name');
      final outputDirectory =
          Platform.environment['LEDGER_CAPTURE_DIR'] ?? 'build/ui-redraw/after';
      final output = File('$outputDirectory/$name.png');
      await output.parent.create(recursive: true);
      await output.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  });
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  for (var attempt = 0;
      attempt < 12 && target.hitTestable().evaluate().isEmpty;
      attempt++) {
    final scrollable = find.byType(Scrollable).first;
    await tester.drag(scrollable, const Offset(0, -240));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}
