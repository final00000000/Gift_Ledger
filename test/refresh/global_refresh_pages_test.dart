import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/screens/event_book_list_screen.dart';
import 'package:gift_ledger/screens/pending_list_screen.dart';
import 'package:gift_ledger/screens/contacts_screen.dart';
import 'package:gift_ledger/screens/contact_detail_screen.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/screens/statistics_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_refresh.dart';
import 'package:gift_ledger/widgets/records/record_summary_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'refresh_fixtures.dart';

const timeout = Timeout(Duration(seconds: 55));
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);
  for (final populated in [false, true]) {
    testWidgets('活动簿${populated ? "短列表" : "空态"}可下拉且失败保留内容', (tester) async {
      final db = RefreshBooks(populated
          ? [
              EventBook(
                  id: 1, name: '测试活动簿', type: '婚礼', date: DateTime(2026, 3, 24))
            ]
          : []);
      await mount(tester, EventBookListScreen(storageService: db));
      expect(db.reads, 1);
      await pull(tester);
      await tester.pumpAndSettle();
      expect(db.reads, 2);
      db.fail = true;
      await pull(tester);
      await tester.pumpAndSettle();
      expect(find.text('刷新失败，请重试'), findsOneWidget);
      expect(find.text(populated ? '测试活动簿' : '暂无活动簿'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: timeout);
    testWidgets('待处理两标签${populated ? "短列表" : "空态"}均可下拉', (tester) async {
      final db = RefreshPending(populated: populated);
      await mount(tester, PendingListScreen(storageService: db));
      expect(db.reads, 1);
      await pull(tester);
      await tester.pumpAndSettle();
      expect(db.reads, 2);
      await tester.tap(find.text('待收 (${populated ? 1 : 0})'));
      await tester.pumpAndSettle();
      await pull(tester);
      await tester.pumpAndSettle();
      expect(db.reads, 3);
      expect(tester.takeException(), isNull);
    }, timeout: timeout);
  }
  testWidgets('待处理跨标签重复刷新共用一次读取，失败可重试', (tester) async {
    final db = RefreshPending(populated: true);
    await mount(tester, PendingListScreen(storageService: db));
    final completion = Completer<List<Gift>>();
    db.next = completion;
    await pull(tester);
    expect(db.reads, 2);
    await tester.tap(find.text('待收 (1)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await pull(tester);
    expect(db.reads, 2);
    completion.complete(db.unreturnedGifts);
    await tester.pumpAndSettle();
    db.next = null;
    db.fail = true;
    await pull(tester);
    await tester.pumpAndSettle();
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    expect(find.text('原有往来备注'), findsOneWidget);
    db.fail = false;
    await tester.tap(find.widgetWithText(SnackBarAction, '重试'));
    await tester.pumpAndSettle();
    expect(db.reads, 4);
    expect(tester.takeException(), isNull);
  }, timeout: timeout);
  testWidgets('跨标签共享刷新失败只由可见标签提示且重试不排队重复提示', (tester) async {
    final db = RefreshPending(populated: true);
    await mount(tester, PendingListScreen(storageService: db));
    final pending = Completer<List<Gift>>();
    db.next = pending;
    await pull(tester);
    await tester.tap(find.text('待收 (1)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await pull(tester);
    expect(db.reads, 2);
    pending.completeError(StateError('共享刷新失败'));
    await tester.pumpAndSettle();
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    db.next = null;
    await tester.tap(find.widgetWithText(SnackBarAction, '重试'));
    await tester.pumpAndSettle();
    expect(db.reads, 3);
    expect(find.text('刷新失败，请重试'), findsNothing, reason: '隐藏标签不能额外排入第二条失败提示');
    expect(tester.takeException(), isNull);
  }, timeout: timeout);

  testWidgets('待处理首次失败退出加载态并能重试', (tester) async {
    final db = RefreshPending()..fail = true;
    await mount(tester, PendingListScreen(storageService: db));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    db.fail = false;
    await tester.tap(find.widgetWithText(OutlinedButton, '重试').first);
    await tester.pumpAndSettle();
    expect(db.reads, 2);
    expect(tester.takeException(), isNull);
  }, timeout: timeout);
  for (final detail in [false, true]) {
    testWidgets('联系人${detail ? "详情" : "名册"}刷新失败保留往来并只显示统一提示', (tester) async {
      final db = RefreshContacts();
      await mount(
          tester,
          detail
              ? ContactDetailScreen(contact: refreshPerson, service: db)
              : ContactsScreen(service: db));
      db.fail = true;
      await pull(tester);
      await tester.pumpAndSettle();
      expect(find.text('刷新失败，请重试'), findsOneWidget);
      expect(find.text(refreshPerson.name), findsWidgets);
      if (detail) expect(find.textContaining('原有往来备注'), findsWidgets);
      expect(find.text('暂时未能载入'), findsNothing);
      db.fail = false;
      await tester.tap(find.widgetWithText(SnackBarAction, '重试'));
      await tester.pumpAndSettle();
      expect(find.text('刷新失败，请重试'), findsNothing);
      expect(tester.takeException(), isNull);
    }, timeout: timeout);
  }
  testWidgets('记录列表刷新保留搜索和旧内容，不重播入场', (tester) async {
    final db = RefreshRecords();
    await mount(tester, RecordListScreen(storageService: db));
    await tester.enterText(find.byType(TextField), '刷新保留');
    await tester.pump(const Duration(milliseconds: 350));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final card = find.byType(RecordSummaryCard);
    final oldElement = tester.element(card);
    final completion = Completer<List<Gift>>();
    db.next = completion;
    await pull(tester);
    expect(db.reads, 3);
    expect(tester.element(card), same(oldElement));
    expect(
        find
            .byType(CircularProgressIndicator)
            .evaluate()
            .where((e) => e.widget is! RefreshProgressIndicator),
        isEmpty);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '刷新保留');
    completion.complete(db.gifts);
    await tester.pumpAndSettle();
    db.next = null;
    expect(tester.element(card), same(oldElement));
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '刷新保留');
    expect(tester.takeException(), isNull);
  }, timeout: timeout);
  testWidgets('记录列表和统计页读取失败都向统一刷新提示传递', (tester) async {
    final records = RefreshRecords();
    await mount(tester, RecordListScreen(storageService: records));
    records.fail = true;
    await pull(tester);
    await tester.pumpAndSettle();
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    expect(find.byType(RecordSummaryCard), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    final statistics = RefreshStatistics();
    await mount(tester, StatisticsScreen(storageService: statistics));
    statistics.fail = true;
    await pull(tester);
    await tester.pumpAndSettle();
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    expect(statistics.reads, 2);
    expect(tester.takeException(), isNull);
  }, timeout: timeout);
}

Future<void> mount(WidgetTester tester, Widget page) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 950);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: page));
  await tester.pumpAndSettle();
}

Future<void> pull(WidgetTester tester) async {
  final refresh = find.byType(AppRefresh).hitTestable().first;
  final rect = tester.getRect(refresh);
  final gesture = await tester
      .startGesture(Offset(rect.center.dx, rect.top + rect.height * 0.22));
  await gesture.moveBy(const Offset(0, 20));
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(const Offset(0, 450));
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.up();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}
