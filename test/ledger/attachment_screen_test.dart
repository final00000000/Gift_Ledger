import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/screens/record_attachments_screen.dart';
import 'package:gift_ledger/services/attachments/attachment_store.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/security_service.dart';

class ReceiptLedger extends LedgerService {
  ReceiptLedger({this.closed = false});
  final bool closed;
  List<String>? savedIds;
  List<String>? comparedIds;
  final gift = Gift(
      id: 1,
      guestId: 1,
      eventBookId: 1,
      amount: 520,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026, 1, 1),
      attachmentIds: ['a_${List.filled(64, '1').join()}']);

  @override
  Future<Gift?> loadGift(int id) async => gift;
  @override
  Future<EventBook?> loadBook(int id) async => EventBook(
      id: 1, name: '活动', type: '婚礼', date: DateTime(2026), isClosed: closed);
  @override
  Future<void> saveGiftAttachments(int id, List<String> ids,
      {List<String>? expectedIds}) async {
    savedIds = ids;
    comparedIds = expectedIds;
  }
}

class UnavailableReceiptStore extends AttachmentStore {
  @override
  Future<Uint8List> loadThumbnail(String id) async =>
      throw const FormatException('missing');
}

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);

  testWidgets('移除先预览，统一保存使用原引用作并发校验', (tester) async {
    final ledger = ReceiptLedger();
    var changes = 0;
    await tester.pumpWidget(MaterialApp(
        home: RecordAttachmentsScreen(
      giftId: 1,
      service: ledger,
      attachmentStore: UnavailableReceiptStore(),
      onChanged: () => changes++,
    )));
    await tester.pumpAndSettle();
    final remove = find.byTooltip('移除凭证');
    await Scrollable.ensureVisible(tester.element(remove), alignment: .5);
    await tester.pumpAndSettle();
    expect(remove.hitTestable(), findsOneWidget);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tester.tap(find.text('移除'));
    await tester.pumpAndSettle();
    expect(ledger.savedIds, isNull);
    expect(find.text('还没有凭证'), findsOneWidget);
    await tester.tap(find.text('保存凭证'));
    await tester.pumpAndSettle();
    expect(ledger.savedIds, isEmpty);
    expect(ledger.comparedIds, ledger.gift.attachmentIds);
    expect(changes, 1);
    expect(find.text('凭证已保存'), findsOneWidget);
  });

  testWidgets('封账只读及320宽1.5倍字保持可读，锁态无图片说明', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!),
      home: RecordAttachmentsScreen(
          giftId: 1,
          service: ReceiptLedger(closed: true),
          attachmentStore: UnavailableReceiptStore()),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('移除凭证'), findsNothing);
    expect(find.text('选择图片'), findsNothing);
    expect(find.text('保存凭证'), findsNothing);
    expect(find.text('此活动已封账，凭证仅供查看。'), findsOneWidget);
    expect(tester.takeException(), isNull);
    security.lock();
    await tester.pump();
    expect(find.text('收礼 · ¥520.00'), findsNothing);
    expect(find.text('凭证无法读取\n请从备份恢复'), findsNothing);
  });
}
