import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/batch_add_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gift_ledger/theme/app_theme.dart';

class BatchRecordingService extends LedgerService {
  BatchRecordingService(this.contacts);
  final List<Guest> contacts;
  List<Gift> savedGifts = [];
  List<Guest> savedGuests = [];
  int calls = 0;
  @override
  Future<List<Guest>> loadContacts() async => contacts;
  @override
  Future<EventBook?> loadBook(int id) async =>
      EventBook(id: id, name: '婚礼', type: '婚礼', date: DateTime(2026, 1, 1));
  @override
  Future<List<Gift>> loadBookGifts(int id) async => [];
  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
      {EntryWriteGuard? guard}) async {
    calls++;
    savedGifts = gifts;
    savedGuests = guests;
    // 与真实领域服务一致，成功后发布通知；页面不应跨 await 再次通知。
    StorageService().recordExternalChange();
    return gifts.length;
  }
}

Finder fields(String hint) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == hint);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('批量同名逐行明确选择不同人，全部一次提交', (tester) async {
    var notifications = 0;
    void onChanged() => notifications++;
    StorageService().addListener(onChanged);
    addTearDown(() => StorageService().removeListener(onChanged));
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = BatchRecordingService([
      Guest(id: 1, name: '张三', relationship: '同事'),
      Guest(id: 2, name: '张三', relationship: '亲戚'),
    ]);
    await _pump(tester, service);
    await tester.enterText(fields('姓名').at(0), '张三');
    await tester.enterText(fields('金额').at(0), '100');
    await tester.enterText(fields('姓名').at(1), '张三');
    await tester.enterText(fields('金额').at(1), '200.50');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    await tester.tap(find.text('同事 · 编号 1'));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    await tester.tap(find.text('亲戚 · 编号 2'));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    await tester.tap(find.text('确认录入 2 笔'));
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect(service.savedGuests.map((guest) => guest.id), [1, 2]);
    expect(service.savedGifts.map((gift) => gift.guestId), [1, 2]);
    expect(service.savedGifts.map((gift) => gift.amount), [100, 200.50]);
    await tester.pump(const Duration(seconds: 3));
    expect(notifications, 1);
  });

  testWidgets('无效金额不提交，也不新建联系人', (tester) async {
    final service = BatchRecordingService([]);
    await _pump(tester, service);
    await tester.enterText(fields('姓名').first, '新联系人');
    await tester.enterText(fields('金额').first, '0');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
    expect(service.savedGuests, isEmpty);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('320宽大字逐行渠道可操作且布局不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!),
      home: BatchAddScreen(
          eventBook: EventBook(
              id: 1, name: '婚礼', type: '婚礼', date: DateTime(2026, 1, 1)),
          ledgerService: BatchRecordingService([])),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('batch-payment-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-payment-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('逐行指定微信后更改默认渠道，实际写入各行独立渠道', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = BatchRecordingService([]);
    await _pump(tester, service);
    await tester.enterText(fields('姓名').at(0), '甲');
    await tester.enterText(fields('金额').at(0), '100');
    await tester.enterText(fields('姓名').at(1), '乙');
    await tester.enterText(fields('金额').at(1), '200');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    Future<void> choose(String key, String channel) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(channel).last);
      await tester.pumpAndSettle();
    }

    await choose('batch-default-payment', '现金');
    await choose('batch-payment-1', '微信');
    await choose('batch-default-payment', '支付宝');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('收礼 · 支付宝 · 1 笔'), findsOneWidget);
    expect(find.text('收礼 · 微信 · 1 笔'), findsOneWidget);
    await tester.tap(find.text('确认录入 2 笔'));
    await tester.pumpAndSettle();
    expect(
        service.savedGifts.map((g) => g.paymentMethod), ['alipay', 'wechat']);
    await tester.pump(const Duration(seconds: 3));
  });
}

Future<void> _pump(WidgetTester tester, BatchRecordingService service) async {
  await tester.pumpWidget(MaterialApp(
      home: BatchAddScreen(
    eventBook:
        EventBook(id: 1, name: '婚礼', type: '婚礼', date: DateTime(2026, 1, 1)),
    ledgerService: service,
  )));
  await tester.pumpAndSettle();
}
