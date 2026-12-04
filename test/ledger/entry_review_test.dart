import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/add_record_assist_service.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';

Gift gift(int? id, int guest,
        {int? book = 1,
        bool received = true,
        double amount = 600,
        String event = '婚礼',
        String channel = 'cash'}) =>
    Gift(
      id: id,
      guestId: guest,
      amount: amount,
      isReceived: received,
      eventType: event,
      eventBookId: book,
      paymentMethod: channel,
      date: DateTime(2026, 1, 1),
    );
Guest guest(int? id, {String? stable}) =>
    Guest(id: id, stableId: stable, name: '同名', relationship: '朋友');
GiftEntry entry(Gift gift, Guest guest, int row) =>
    GiftEntry(gift: gift, guest: guest, lineNumber: row);

void main() {
  test('5000行相同记录的核对保留有限对照，排除后不遗漏剩余重复', () {
    final review = EntryReview(
        guard: const EntryWriteGuard(),
        existing: [],
        entries:
            List.generate(5000, (i) => entry(gift(null, 1), guest(1), i + 1)));
    final duplicates = review.duplicates({});
    expect(duplicates.length, 4999);
    expect(duplicates[4999]!.length, 5);
    final afterExcluding = review.duplicates({0, 1, 2, 3, 4});
    expect(afterExcluding.length, 4994);
    expect(afterExcluding[6]!.first.lineNumber, 6);
  });
  test('同一活动按身份、方向和整数分查重，日期和渠道供人工核对', () {
    final review = EntryReview(guard: const EntryWriteGuard(), existing: [
      gift(1, 1)
    ], entries: [
      entry(gift(null, 1, channel: 'wechat').copyWith(date: DateTime(2026, 2)),
          guest(1), 1),
      entry(gift(null, 2), guest(2), 2),
      entry(gift(null, 1, received: false), guest(1), 3),
      entry(gift(null, 1, book: 2), guest(1), 4),
      entry(gift(null, 1, amount: 600.01), guest(1), 5),
      entry(gift(null, 1, book: null), guest(1), 6),
    ]);
    expect(review.duplicates({}).keys, [0]);
    expect(review.duplicates({})[0]!.single.gift.id, 1);
  });

  test('新建身份按稳定ID查本批重复，跳过前一行后重新计算', () {
    final review =
        EntryReview(guard: const EntryWriteGuard(), existing: [], entries: [
      entry(gift(null, 0), guest(null, stable: 'a'), 1),
      entry(gift(null, 0), guest(null, stable: 'b'), 2),
      entry(gift(null, 0), guest(null, stable: 'a'), 3),
    ]);
    expect(review.duplicates({}).keys, [2]);
    expect(review.duplicates({})[2]!.single.lineNumber, 1);
    expect(review.duplicates({0}), isEmpty);
  });

  test('编辑排除自身，仍能发现另一笔相同记录', () {
    final review = EntryReview(
        guard: const EntryWriteGuard(),
        existing: [gift(1, 1), gift(2, 1)],
        entries: [entry(gift(1, 1), guest(1), 1)]);
    expect(review.duplicates({})[0]!.map((match) => match.gift.id), [2]);
  });

  test('回礼候选跨事由、不同金额，同事由优先且排除已处理及其他身份', () {
    final pending = [
      gift(1, 1, amount: 800),
      gift(2, 1, event: '满月', amount: 500),
      gift(3, 2),
      gift(4, 1, received: false),
      gift(5, 1).copyWith(isReturned: true),
      gift(6, 1).copyWith(relatedRecordId: 7),
    ];
    final matches = const AddRecordAssistService().findLinkCandidates(
        guestId: 1, isReceived: false, eventType: '满月', pendingGifts: pending);
    expect(matches.map((g) => g.id), [2, 1]);
  });
}
