import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/add_record_assist_service.dart';

void main() {
  const service = AddRecordAssistService();
  final first = Guest(id: 1, name: '张三', relationship: '同事', aliases: ['阿三']);
  final second = Guest(id: 2, name: '张三', relationship: '亲戚');
  final gift = Gift(
      id: 1,
      guestId: 2,
      amount: 500,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026, 1, 1));

  test('姓名建议同时支持别名，结果不丢联系人身份', () {
    expect(service.filterGuests([first, second], '阿三').single.id, 1);
    expect(
        service.filterGuests([first, second], '张三').map((g) => g.id), [1, 2]);
  });
  test('未指定身份时不会把同名首个联系人用于关联', () {
    expect(
        service.findMatchingGift(
            guestName: '张三',
            eventType: '婚礼',
            pendingGifts: [gift],
            guests: [first, second]),
        isNull);
  });
  test('明确身份后只建议该人的往来记录', () {
    expect(
        service.findMatchingGift(
            guestName: '张三',
            guestId: 1,
            eventType: '婚礼',
            pendingGifts: [gift],
            guests: [first, second]),
        isNull);
    expect(
        service
            .findMatchingGift(
                guestName: '张三',
                guestId: 2,
                eventType: '婚礼',
                pendingGifts: [gift],
                guests: [first, second])
            ?.matchedGift
            .id,
        1);
  });
}
