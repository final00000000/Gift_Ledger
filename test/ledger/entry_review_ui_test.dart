import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/screens/batch_add_screen.dart';
import 'package:gift_ledger/screens/paste_import_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/add_record/gift_link_picker.dart';
import 'package:gift_ledger/widgets/ledger/entry_review_sheet.dart';

const captureUi = bool.fromEnvironment('CAPTURE_ENTRY_UI');
final person = Guest(id: 1, name: '林知秋', relationship: '朋友');
Gift record(
        {int? id,
        int? book = 1,
        double amount = 800,
        String channel = 'cash'}) =>
    Gift(
        id: id,
        guestId: 1,
        amount: amount,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(2026, 10, 1),
        eventBookId: book,
        paymentMethod: channel);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    if (captureUi) {
      final font = FontLoader('EntryPreviewChinese')
        ..addFont(File('C:/Windows/Fonts/msyh.ttc')
            .readAsBytes()
            .then(ByteData.sublistView));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await Future.wait([font.load(), icons.load()]);
    }
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);
  for (final width in [390.0, 320.0]) {
    if (captureUi) {
      testWidgets('逐行渠道视觉检查 ${width.toInt()}', (tester) async {
        final book = EventBook(
            id: 1, name: '婚礼礼簿', type: '婚礼', date: DateTime(2026, 10, 1));
        var root = await openPreview(tester, width, (context) async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BatchAddScreen(eventBook: book)));
        });
        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        await capture(tester, root, 'batch-${width.toInt()}');
        root = await openPreview(tester, width, (context) async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PasteImportScreen(
                  eventBook: book,
                  initialPaymentMethod: 'cash',
                  onSubmit: (_) async {})));
        });
        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.byKey(const ValueKey('paste-source')), '林知秋 800\n陈予安 600');
        await tester.tap(find.text('核对名单'));
        await tester.pumpAndSettle();
        await capture(tester, root, 'paste-${width.toInt()}');
      });
    }
    testWidgets('核对弹层逐行处理、渠道合计和隐私 ${width.toInt()}', (tester) async {
      List<GiftEntry>? selected;
      final review = EntryReview(guard: const EntryWriteGuard(), existing: [
        record(id: 1)
      ], entries: [
        GiftEntry(
            gift: record(channel: 'wechat'), guest: person, lineNumber: 2),
        GiftEntry(
            gift: record(amount: 600, channel: 'alipay'),
            guest: person,
            lineNumber: 5),
      ]);
      final root = await openPreview(tester, width, (context) async {
        selected = await showEntryReview(context, review);
      });
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<FilledButton>(
                  find.widgetWithText(FilledButton, '确认录入 2 笔'))
              .onPressed,
          isNull);
      await capture(tester, root, 'duplicates-${width.toInt()}');
      await tester.ensureVisible(find.text('跳过这笔'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('跳过这笔'));
      await tester.pumpAndSettle();
      expect(find.text('确认录入 1 笔'), findsOneWidget);
      SecurityService().lock();
      await tester.pumpAndSettle();
      expect(find.text('第 2 行 · 林知秋'), findsNothing);
      SecurityService().unlock();
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认录入 1 笔'));
      await tester.pumpAndSettle();
      expect(selected!.single.lineNumber, 5);
      expect(selected!.single.gift.paymentMethod, 'alipay');
      expect(tester.takeException(), isNull);
    });

    testWidgets('往来选择弹层、封账禁选和隐私 ${width.toInt()}', (tester) async {
      GiftLinkChoice? selected;
      final root = await openPreview(tester, width, (context) async {
        selected = await showGiftLinkPicker(context,
            name: person.name,
            candidates: [
              record(id: 1, book: 1),
              record(id: 2, book: 2, amount: 600),
            ],
            books: {
              1: EventBook(
                  id: 1, name: '林知秋的婚礼', type: '婚礼', date: DateTime(2026)),
              2: EventBook(
                  id: 2,
                  name: '往年婚礼',
                  type: '婚礼',
                  date: DateTime(2025),
                  isClosed: true),
            },
            selectedId: 1);
      });
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await capture(tester, root, 'links-${width.toInt()}');
      await tester.tap(find.byKey(const ValueKey('link-choice-2')));
      await tester.pumpAndSettle();
      SecurityService().lock();
      await tester.pumpAndSettle();
      expect(find.text('林知秋的往来'), findsNothing);
      SecurityService().unlock();
      await tester.pumpAndSettle();
      await tester.tap(find.text('使用此关联'));
      await tester.pumpAndSettle();
      expect(selected!.gift!.id, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('确认真实第二笔可保留，取消核对返回空结果', (tester) async {
    List<GiftEntry>? selected;
    final review = EntryReview(guard: const EntryWriteGuard(), existing: [
      record(id: 1)
    ], entries: [
      GiftEntry(gift: record(channel: 'wechat'), guest: person, lineNumber: 1)
    ]);
    await openPreview(tester, 390, (context) async {
      selected = await showEntryReview(context, review);
    });
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回修改'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('确实是另一笔'));
    await tester.tap(find.text('确实是另一笔'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认录入 1 笔'));
    await tester.pumpAndSettle();
    expect(selected!.single.gift.paymentMethod, 'wechat');
  });
}

Future<GlobalKey> openPreview(WidgetTester tester, double width,
    Future<void> Function(BuildContext) open) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  final theme = AppTheme.lightTheme;
  await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: !captureUi
            ? theme
            : theme.copyWith(
                textTheme:
                    theme.textTheme.apply(fontFamily: 'EntryPreviewChinese'),
                primaryTextTheme: theme.primaryTextTheme
                    .apply(fontFamily: 'EntryPreviewChinese'),
                appBarTheme: theme.appBarTheme.copyWith(
                    titleTextStyle: theme.appBarTheme.titleTextStyle
                        ?.copyWith(fontFamily: 'EntryPreviewChinese'))),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(width == 320 ? 1.5 : 1)),
            child: child!),
        home: Builder(
            builder: (context) => Scaffold(
                appBar: AppBar(title: const Text('随礼记')),
                body: Center(
                    child: FilledButton(
                        onPressed: () => open(context),
                        child: const Text('打开'))))),
      )));
  await tester.pumpAndSettle();
  return key;
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  expect(tester.takeException(), isNull);
  if (!captureUi) return;
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final output = File('build/entry-preview/$name.png');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}
