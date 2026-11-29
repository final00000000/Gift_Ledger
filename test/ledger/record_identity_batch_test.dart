import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/batch_add_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BatchRecordingService extends LedgerService {
  BatchRecordingService(this.contacts);
  final List<Guest> contacts;
  List<Gift> savedGifts = [];
  List<Guest> savedGuests = [];
  int calls = 0;
  @override
  Future<List<Guest>> loadContacts() async => contacts;
  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) async {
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
