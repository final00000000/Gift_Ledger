import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/ledger/paste_preview.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/ledger/paste_submission.dart';

final _book =
    EventBook(id: 1, name: '活动', type: '婚礼', date: DateTime(2026, 3, 1));
const _rows = [
  PasteRecord(name: '张三', amountCents: 10000, lineNumber: 1),
  PasteRecord(name: '张三', amountCents: 20000, lineNumber: 2)
];

class _PasteStorage extends LedgerService {
  List<Guest> contacts = [];
  List<Guest> insertedContacts = [];
  List<Gift> insertedGifts = [];
  bool closed = false;
  int writes = 0;
  @override
  Future<EventBook?> loadBook(int id) async => _book.copyWith(isClosed: closed);
  @override
  Future<List<Guest>> loadContacts() async => contacts;
  @override
  Future<List<Gift>> loadBookGifts(int id) async => [];
  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
      {EntryWriteGuard? guard}) async {
    writes++;
    insertedContacts = guests;
    insertedGifts = gifts;
    return gifts.length;
  }
}

void main() {
  test('名单新增身份在批内复用，所有行一次提交', () async {
    final service = _PasteStorage();
    final count = await submitPasteRecords(
        service: service,
        book: _book,
        records: _rows,
        canSubmit: () => true,
        resolveContact: (_, candidates) async => candidates.single);
    expect(count, 2);
    expect(service.writes, 1);
    expect(service.insertedContacts[0].stableId, isNotNull);
    expect(service.insertedContacts[0].stableId,
        service.insertedContacts[1].stableId);
    expect(service.insertedGifts.map((g) => g.amount), [100, 200]);
  });

  test('同名必须显式选择，取消后不写任何记录', () async {
    final service = _PasteStorage()
      ..contacts = [
        Guest(id: 1, name: '张三', relationship: '同事'),
        Guest(id: 2, name: '张三', relationship: '亲戚'),
      ];
    await expectLater(
        submitPasteRecords(
            service: service,
            book: _book,
            records: _rows,
            canSubmit: () => true,
            resolveContact: (_, candidates) async {
              expect(candidates.length, 2);
              return null;
            }),
        throwsStateError);
    expect(service.writes, 0);
  });

  test('选择第二位同名联系人后保持其ID', () async {
    final service = _PasteStorage()
      ..contacts = [
        Guest(id: 1, name: '张三', relationship: '同事'),
        Guest(id: 2, name: '张三', relationship: '亲戚'),
      ];
    var confirmations = 0;
    await submitPasteRecords(
        service: service,
        book: _book,
        records: _rows,
        canSubmit: () => true,
        resolveContact: (_, candidates) async {
          confirmations++;
          return candidates.last;
        });
    expect(confirmations, 2);
    expect(service.insertedContacts.map((g) => g.id), [2, 2]);
    expect(service.insertedGifts.map((g) => g.guestId), [2, 2]);
  });

  test('封账或锁定状态不写入名单', () async {
    final service = _PasteStorage()..closed = true;
    await expectLater(
        submitPasteRecords(
            service: service,
            book: _book,
            records: _rows,
            canSubmit: () => true,
            resolveContact: (_, __) async => null),
        throwsStateError);
    service.closed = false;
    await expectLater(
        submitPasteRecords(
            service: service,
            book: _book,
            records: _rows,
            canSubmit: () => false,
            resolveContact: (_, __) async => null),
        throwsStateError);
    expect(service.writes, 0);
  });

  test('两行同名可以分别选择两位联系人，取消第二行时整批不写入', () async {
    final service = _PasteStorage()
      ..contacts = [
        Guest(id: 1, name: '张三', relationship: '同事'),
        Guest(id: 2, name: '张三', relationship: '亲戚'),
      ];
    var row = 0;
    await submitPasteRecords(
        service: service,
        book: _book,
        records: _rows,
        canSubmit: () => true,
        resolveContact: (_, candidates) async => candidates[row++]);
    expect(service.insertedGifts.map((gift) => gift.guestId), [1, 2]);
    expect(service.writes, 1);
    row = 0;
    await expectLater(
        submitPasteRecords(
            service: service,
            book: _book,
            records: _rows,
            canSubmit: () => true,
            resolveContact: (_, candidates) async =>
                row++ == 0 ? candidates.first : null),
        throwsStateError);
    expect(service.writes, 1);
  });

  test('取消重复核对后重试保留新联系人身份与逐行渠道', () async {
    final service = _PasteStorage();
    final selections = <int, (String, Guest)>{};
    String? originalIdentity;
    const rows = [
      PasteRecord(
          name: '新人', amountCents: 60000, lineNumber: 1, paymentMethod: 'cash'),
      PasteRecord(
          name: '新人',
          amountCents: 60000,
          lineNumber: 3,
          paymentMethod: 'wechat'),
    ];
    await expectLater(
        submitPasteRecords(
            service: service,
            book: _book,
            records: rows,
            canSubmit: () => true,
            contactSelections: selections,
            resolveContact: (_, candidates) async => candidates.single,
            reviewEntries: (review) async {
              originalIdentity = review.entries.first.guest.stableId;
              expect(review.duplicates({}).keys, [1]);
              return null;
            }),
        throwsStateError);
    expect(service.writes, 0);
    await submitPasteRecords(
        service: service,
        book: _book,
        records: rows,
        canSubmit: () => true,
        contactSelections: selections,
        resolveContact: (_, __) async => throw StateError('已确认身份应复用'),
        reviewEntries: (review) async {
          expect(review.entries.first.guest.stableId, originalIdentity);
          return [review.entries.last];
        });
    expect(service.insertedGifts.single.paymentMethod, 'wechat');
    expect(service.insertedGifts.single.amount, 600);
  });
}
