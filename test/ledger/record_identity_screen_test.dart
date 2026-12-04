import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/add_record_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../add_record_screen_note_guard_test.dart' show RecordingStorageService;

class IdentityStorage extends RecordingStorageService {
  IdentityStorage(this.guests);
  final List<Guest> guests;
  @override
  Future<List<Guest>> getAllGuests() async => guests;
}

class PendingIdentityStorage extends IdentityStorage {
  PendingIdentityStorage(super.guests);
  @override
  Future<List<Gift>> getUnreturnedGifts() async => [
        Gift(
            id: 12,
            guestId: 2,
            amount: 500,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2026, 1, 1))
      ];
}

class ReviewedSingleStorage extends LedgerService {
  final book = EventBook(id: 1, name: '婚礼礼簿', type: '婚礼', date: DateTime(2026));
  final existing = Gift(
      id: 30,
      guestId: 2,
      amount: 500,
      isReceived: true,
      eventType: '婚礼',
      eventBookId: 1,
      date: DateTime(2026),
      paymentMethod: 'cash');
  Gift? saved;
  EntryWriteGuard? savedGuard;
  @override
  Future<EventBook?> loadBook(int id) async => book;
  @override
  Future<List<Gift>> loadBookGifts(int id) async => [existing];
  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
      {EntryWriteGuard? guard}) async {
    saved = gifts.single;
    savedGuard = guard;
    return gifts.length;
  }
}

Finder get nameField => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == '联系人姓名');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final one = Guest(id: 1, name: '张三', relationship: '同事');
  final two = Guest(id: 2, name: '张三', relationship: '亲戚');
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('按ID预填同名联系人并保存渠道，不自动选第一个人', (tester) async {
    final storage = IdentityStorage([one, two]);
    await tester.pumpWidget(MaterialApp(
        home: AddRecordScreen(
      prefillGuestId: 2,
      prefillGuestName: '张三',
      prefillAmount: 88.88,
      storageService: storage,
    )));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(AppSelectionField<String>));
    await tester.tap(find.byType(AppSelectionField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信').last);
    await tester.pumpAndSettle();
    await _save(tester);
    expect(storage.lastCreatedGuest?.id, 2);
    expect(storage.lastCreatedGift?.guestId, 2);
    expect(storage.lastCreatedGift?.amount, 88.88);
    expect(storage.lastCreatedGift?.paymentMethod, 'wechat');
  });

  testWidgets('手输同名姓名需明确选择，再以所选ID保存', (tester) async {
    final storage = IdentityStorage([one, two]);
    await tester.pumpWidget(MaterialApp(
        home: AddRecordScreen(
      prefillAmount: 200,
      storageService: storage,
    )));
    await tester.pumpAndSettle();
    await tester.enterText(nameField, '张三');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    expect(find.text('这笔记给谁？'), findsOneWidget);
    expect(storage.lastCreatedGift, isNull);
    await tester.tap(find.text('亲戚 · 编号 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认写入'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(storage.lastCreatedGuest?.id, 2);
  });

  testWidgets('编辑姓名和金额时保留关联、隐私资料、附件与稳定身份', (tester) async {
    final contact = Guest(
        id: 1,
        name: '张三',
        relationship: '朋友',
        phone: '10086',
        note: '老同学',
        aliases: ['阿三'],
        stableId: 'person-a');
    final storage = IdentityStorage([contact]);
    final original = Gift(
        id: 3,
        guestId: 1,
        amount: 88.88,
        isReceived: false,
        eventType: '婚礼',
        date: DateTime(2026, 1, 1),
        note: '旧备注',
        relatedRecordId: 2,
        isReturned: true,
        remindedCount: 3,
        returnDueDate: DateTime(2026, 7, 1),
        stableId: 'gift-a',
        paymentMethod: 'bank',
        attachmentIds: ['receipt-a']);
    await tester.pumpWidget(MaterialApp(
        home: AddRecordScreen(
      editingGift: original,
      editingGuest: contact,
      storageService: storage,
    )));
    await tester.pumpAndSettle();
    await tester.enterText(nameField, '张三新名');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await _save(tester);
    final updated = storage.lastUpdatedGift!;
    expect(updated.relatedRecordId, 2);
    expect(updated.isReturned, isTrue);
    expect(updated.remindedCount, 3);
    expect(updated.returnDueDate, original.returnDueDate);
    expect(updated.attachmentIds, ['receipt-a']);
    expect(updated.paymentMethod, 'bank');
    expect(updated.stableId, 'gift-a');
    expect(updated.amount, 88.88);
    expect(storage.lastUpdatedGuest?.id, 1);
    expect(storage.lastUpdatedGuest?.phone, '10086');
    expect(storage.lastUpdatedGuest?.note, '老同学');
    expect(storage.lastUpdatedGuest?.aliases, ['阿三']);
    expect(storage.lastUpdatedGuest?.stableId, 'person-a');
  });

  testWidgets('关联建议先确认再写入，新记录携带源记录ID', (tester) async {
    final storage = PendingIdentityStorage([one, two]);
    await tester.pumpWidget(MaterialApp(
        home: AddRecordScreen(
      prefillGuestId: 2,
      prefillGuestName: '张三',
      prefillAmount: 500,
      prefillIsReceived: false,
      storageService: storage,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    expect(storage.lastCreatedGift, isNull);
    expect(find.text('张三的往来'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('link-choice-12')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用此关联'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认写入'));
    await tester.pumpAndSettle();
    expect(storage.lastCreatedGift?.relatedRecordId, 12);
    expect(storage.lastCreatedGift?.guestId, 2);
    expect(storage.lastCreatedGift?.isReturned, isTrue);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('活动单笔查重可返回修改，确认保留后携带核对版本写入', (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ledger = ReviewedSingleStorage();
    await tester.pumpWidget(MaterialApp(
        home: AddRecordScreen(
      prefillGuestId: 2,
      prefillGuestName: '张三',
      prefillAmount: 500,
      prefillIsReceived: true,
      initialEventBookId: 1,
      storageService: IdentityStorage([one, two]),
      ledgerService: ledger,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    expect(find.text('核对本次录入'), findsOneWidget);
    expect(ledger.saved, isNull);
    await tester.tap(find.byTooltip('返回修改'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确实是另一笔'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认录入 1 笔'));
    await tester.pumpAndSettle();
    expect(ledger.saved, isNull);
    await tester.tap(find.text('确认写入'));
    await tester.pumpAndSettle();
    expect(ledger.saved?.guestId, 2);
    expect(ledger.savedGuard?.books.keys, [1]);
    await tester.pump(const Duration(seconds: 3));
  });
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('保存记录'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('确认写入'));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 3));
}
