import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/backup/backup_planner.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';

Map<String, dynamic> emptyBackup() => {
      'version': 3,
      'guests': <Map<String, dynamic>>[],
      'eventBooks': <Map<String, dynamic>>[],
      'gifts': <Map<String, dynamic>>[]
    };

Map<String, dynamic> sampleBackup({bool legacy = false}) {
  final guest = Guest(
      id: 7,
      stableId: legacy ? null : 'person-A',
      name: '张三',
      relationship: '同事',
      aliases: const ['老张']);
  final book = EventBook(
      id: 9,
      stableId: legacy ? null : 'book-A',
      name: '春日礼簿',
      type: '婚礼',
      date: DateTime(2026, 1, 1),
      createdAt: DateTime(2026, 1, 1));
  final gift = Gift(
      id: 10,
      stableId: legacy ? null : 'gift-A',
      guestId: 7,
      eventBookId: 9,
      amount: 200,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026, 1, 1),
      relatedRecordId: 11,
      isReturned: true);
  return {
    'version': legacy ? '2.0' : 3,
    'guests': [guest.toMap()],
    'eventBooks': [book.toMap()],
    'gifts': [
      gift.toMap(),
      gift
          .copyWith(
              id: 11,
              stableId: legacy ? null : 'gift-B',
              relatedRecordId: 10,
              isReceived: false)
          .toMap()
    ]
  };
}

void main() {
  const planner = BackupPlanner();
  for (final legacy in [true, false]) {
    test('${legacy ? "旧版" : "新版"}备份重映射全部关联并可重复恢复', () {
      final bytes = utf8.encode(jsonEncode(sampleBackup(legacy: legacy)));
      final plan = planner.preview(bytes, emptyBackup());
      expect(plan.canApply, isTrue, reason: plan.errors.toString());
      expect(plan.sourceFormatVersion, legacy ? '2.0' : '3');
      expect(plan.legacyIdentityCount, legacy ? 4 : 0);
      expect(plan.newGifts, 2);
      final gifts = (plan.mergedSnapshot['gifts'] as List).cast<Map>();
      expect(gifts[0]['relatedRecordId'], gifts[1]['id']);
      expect(gifts[1]['relatedRecordId'], gifts[0]['id']);
      expect(gifts[0]['guestId'], 1);
      expect(gifts[0]['eventBookId'], 1);
      final again = planner.preview(bytes, plan.mergedSnapshot);
      expect(again.canApply, isTrue, reason: again.errors.toString());
      expect(again.newGifts, 0);
      expect(again.newGuests, 0);
      expect(again.duplicates, 4);
    });
  }
  test('不同稳定身份的同名联系人保留独立且要求核对', () {
    final current = emptyBackup();
    current['guests'] = [
      Guest(id: 4, stableId: 'another-person', name: '张三', relationship: '朋友')
          .toMap()
    ];
    final plan =
        planner.preview(utf8.encode(jsonEncode(sampleBackup())), current);
    expect(plan.newGuests, 1);
    expect(plan.possibleDuplicates, 1);
    expect((plan.mergedSnapshot['gifts'] as List).first['guestId'], 5);
  });
  test('恢复沿用已删除身份的高水位，三类编号均不复用', () {
    final current = emptyBackup();
    current['guests'] = [
      Guest(id: 1, stableId: 'kept-person', name: '李四', relationship: '朋友')
          .toMap()
    ];
    current['nextIds'] = {'guests': 10, 'eventBooks': 20, 'gifts': 30};
    final plan =
        planner.preview(utf8.encode(jsonEncode(sampleBackup())), current);
    expect(plan.canApply, isTrue, reason: plan.errors.toString());
    final guests = plan.mergedSnapshot['guests'] as List;
    final gifts = plan.mergedSnapshot['gifts'] as List;
    expect(guests.last['id'], 10);
    expect((plan.mergedSnapshot['eventBooks'] as List).single['id'], 20);
    expect(gifts.first['id'], 30);
    expect(gifts.last['id'], 31);
    expect(gifts.first['guestId'], 10);
    expect(gifts.first['relatedRecordId'], 31);
    expect(plan.mergedSnapshot['nextIds'],
        {'guests': 11, 'eventBooks': 21, 'gifts': 32});
    final again = planner.preview(
        utf8.encode(jsonEncode(sampleBackup())), plan.mergedSnapshot);
    expect(again.newGifts, 0);
    expect(again.mergedSnapshot['nextIds'], plan.mergedSnapshot['nextIds']);
  });
  test('缺失关联、缺失附件禁止提交，预检不改变输入', () {
    final input = sampleBackup();
    (input['gifts'] as List).first['relatedRecordId'] = 999;
    (input['gifts'] as List).first['attachmentIds'] = '["a_missing"]';
    final current = emptyBackup();
    final before = jsonEncode(current);
    final plan = planner.preview(utf8.encode(jsonEncode(input)), current);
    expect(plan.canApply, isFalse);
    expect(plan.errors.length, greaterThanOrEqualTo(2));
    expect(jsonEncode(current), before);
  });
  test('拒绝单向还礼关联', () {
    final input = sampleBackup();
    (input['gifts'] as List)[1]['relatedRecordId'] = null;
    final plan = planner.preview(utf8.encode(jsonEncode(input)), emptyBackup());
    expect(plan.canApply, isFalse);
    expect(plan.errors.join(' '), contains('双向'));
  });
  test('拒绝联系人或收送方向不匹配的还礼关联', () {
    for (final mismatch in ['contact', 'direction']) {
      final input = sampleBackup();
      if (mismatch == 'contact') {
        (input['guests'] as List).add(Guest(
          id: 8,
          stableId: 'person-B',
          name: '李四',
          relationship: '朋友',
        ).toMap());
        (input['gifts'] as List)[1]['guestId'] = 8;
      } else {
        (input['gifts'] as List)[1]['isReceived'] = true;
      }
      final plan =
          planner.preview(utf8.encode(jsonEncode(input)), emptyBackup());
      expect(plan.canApply, isFalse, reason: mismatch);
      expect(plan.errors.join(' '), contains('双向'), reason: mismatch);
    }
  });
  test('拒绝双方未同时标记已还的备份关联', () {
    final input = sampleBackup();
    (input['gifts'] as List)[1]['isReturned'] = false;
    final plan = planner.preview(utf8.encode(jsonEncode(input)), emptyBackup());
    expect(plan.canApply, isFalse);
    expect(plan.errors.join(' '), contains('双方均标记已还'));
  });
  test('备份金额拒绝超过分精度，本地旧快照仍可规范化', () {
    final input = sampleBackup();
    (input['gifts'] as List).first['amount'] = 12.345;
    expect(() => planner.preview(utf8.encode(jsonEncode(input)), emptyBackup()),
        throwsFormatException);

    final legacyLocal = sampleBackup();
    (legacyLocal['gifts'] as List).first['amount'] = 12.345;
    expect(normalizeSnapshot(legacyLocal)['gifts'], isNotEmpty);
  });
  test('备份金额精度校验接受合法的最大两位小数金额', () {
    final input = sampleBackup();
    (input['gifts'] as List).first['amount'] = 999999999.99;
    final plan = planner.preview(utf8.encode(jsonEncode(input)), emptyBackup());
    expect(plan.canApply, isTrue, reason: plan.errors.toString());
  });
  test('相同身份内容冲突不覆盖本地', () {
    final bytes = utf8.encode(jsonEncode(sampleBackup()));
    final current = planner.preview(bytes, emptyBackup()).mergedSnapshot;
    (current['gifts'] as List).first['amount'] = 500.0;
    final plan = planner.preview(bytes, current);
    expect(plan.canApply, isFalse);
    expect((plan.mergedSnapshot['gifts'] as List).first['amount'], 500);
  });
  test('非法版本、重复ID与非法金额立即拒绝', () {
    expect(() => planner.preview(utf8.encode('{"version":99}'), emptyBackup()),
        throwsFormatException);
    final duplicate = sampleBackup();
    (duplicate['guests'] as List).add((duplicate['guests'] as List).first);
    expect(
        () =>
            planner.preview(utf8.encode(jsonEncode(duplicate)), emptyBackup()),
        throwsFormatException);
    final invalid = sampleBackup();
    (invalid['gifts'] as List).first['amount'] = -1;
    expect(
        () => planner.preview(utf8.encode(jsonEncode(invalid)), emptyBackup()),
        throwsFormatException);
  });
}
