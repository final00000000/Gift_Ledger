import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/gift_list_item.dart';
import 'package:gift_ledger/widgets/gift_note_preview.dart';
import 'package:gift_ledger/widgets/records/pending_gift_card.dart';
import 'package:gift_ledger/widgets/records/record_summary_card.dart';
import 'package:gift_ledger/widgets/timeline_list_item.dart';

const privateName = '隐私测试联系人';
const privateNote = '隐私测试联系人收到768元';
final guest = Guest(id: 1, name: privateName, relationship: '朋友');
final gift = Gift(
  id: 1,
  guestId: 1,
  amount: 768,
  isReceived: true,
  eventType: EventTypes.wedding,
  date: DateTime(2026, 3, 24),
  note: privateNote,
);

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  final cards = <String, Widget Function()>{
    '礼金卡片': () => GiftListItem(gift: gift, guest: guest),
    '首页时间轴': () => TimelineListItem(
          gift: gift,
          guest: guest,
          enableAnimations: false,
        ),
    '记录摘要': () => RecordSummaryCard(
          gift: gift,
          guest: guest,
          solarDate: '03-24',
          lunarDate: '二月初六',
          itemColor: Colors.red,
        ),
    '待处理卡片': () => PendingGiftCard(
          gift: gift,
          guest: guest,
          lunarDate: '二月初六',
          daysText: '已过10天',
          statusColor: Colors.orange,
        ),
  };

  for (final entry in cards.entries) {
    testWidgets('${entry.key}同时隐藏姓名金额备注，解锁后正常恢复', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: Center(child: entry.value())),
          ),
        );
        await tester.pump();
        expectSensitiveContentHidden();

        security.unlock();
        await tester.pump();
        expect(find.text(privateName), findsOneWidget);
        expect(find.textContaining('¥768'), findsOneWidget);
        expect(find.text(privateNote), findsOneWidget);

        security.lock();
        await tester.pump();
        expectSensitiveContentHidden();
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('备注浮层已经打开时锁定会立即移除原文', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      security.unlock();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GiftNotePreview(note: privateNote),
          ),
        ),
      );
      expect(find.byTooltip(privateNote), findsOneWidget);
      await tester.longPress(find.text(privateNote));
      await tester.pump(const Duration(milliseconds: 600));
      security.lock();
      await tester.pump();
      expectSensitiveContentHidden();
    } finally {
      semantics.dispose();
    }
  });
}

void expectSensitiveContentHidden() {
  expect(find.textContaining(privateName, skipOffstage: false), findsNothing);
  expect(find.textContaining('768', skipOffstage: false), findsNothing);
  expect(find.byTooltip(privateNote), findsNothing);
  expect(find.bySemanticsLabel(RegExp(privateName)), findsNothing);
}
