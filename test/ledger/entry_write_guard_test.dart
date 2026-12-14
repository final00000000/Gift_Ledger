import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/database_service_native.dart' as native;
import 'package:gift_ledger/services/database_service_web_indexed.dart' as web;
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';
import 'fake_indexed_ledger_storage.dart';
import 'storage_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final backend in ['native', 'web']) {
    group(backend, () {
      // 两个平台有相同的存储接口，逐项执行相同的业务验收。
      late dynamic store;
      Database? db;
      late Guest contact;
      late EventBook book;
      Gift record({double amount = 600, bool received = true, int? related}) =>
          Gift(
              guestId: contact.id!,
              amount: amount,
              isReceived: received,
              eventType: received ? '婚礼' : '满月',
              date: DateTime(2026),
              eventBookId: book.id,
              paymentMethod: 'wechat',
              relatedRecordId: related,
              isReturned: related != null);
      setUp(() async {
        if (backend == 'native') {
          db = await createLegacyDatabase();
          store = native.NativeDatabaseService.forTesting(db!);
        } else {
          SharedPreferences.setMockInitialValues({});
          store = web.NativeDatabaseService.forTesting(
            indexedStorage: FakeIndexedLedgerStorage(),
          );
        }
        final personId = await store
            .insertGuest(Guest(name: '张三', relationship: '朋友')) as int;
        contact = (await store.getGuestById(personId)) as Guest;
        final bookId = await store.insertEventBook(
            EventBook(name: '婚礼礼簿', type: '婚礼', date: DateTime(2026))) as int;
        book = (await store.getEventBookById(bookId)) as EventBook;
      });
      tearDown(() async {
        await db?.close();
        db = null;
      });

      Future<EntryWriteGuard> guard({List<Gift> records = const []}) async =>
          EntryWriteGuard(books: {
            book.id!: bookReviewDigest(
                book, (await store.getGiftsByEventBook(book.id!)) as List<Gift>)
          }, records: {
            for (final record in records) record.id!: record
          });

      test('跨事由不同金额关联在一次事务内写入双向关系', () async {
        final sourceId = await store.insertGift(record(amount: 800)) as int;
        final source = (await store.getGiftById(sourceId)) as Gift;
        final reviewed = await guard(records: [source]);
        await store.insertGiftEntries([
          record(amount: 1000, received: false, related: sourceId)
        ], [
          contact
        ], guard: reviewed);
        final gifts = (await store.getAllGifts()) as List<Gift>;
        final returned = gifts.singleWhere((g) => g.id != sourceId);
        final original = gifts.singleWhere((g) => g.id == sourceId);
        expect(returned.relatedRecordId, sourceId);
        expect(original.relatedRecordId, returned.id);
        expect(original.isReturned && returned.isReturned, isTrue);
        expect(returned.paymentMethod, 'wechat');
      });

      test('核对后新增相同记录时整批拒绝并保留原账本', () async {
        final reviewed = await guard();
        await store.insertGift(record());
        final before = snapshotDigest(
            (await store.exportSnapshot()) as Map<String, dynamic>);
        await expectLater(
            store.insertGiftEntries(
                [record(), record(amount: 800)], [contact, contact],
                guard: reviewed),
            throwsStateError);
        expect(
            snapshotDigest(
                (await store.exportSnapshot()) as Map<String, dynamic>),
            before);
      });

      test('原礼已手动处理后不能再关联，失败不留下半条记录', () async {
        final sourceId = await store.insertGift(record()) as int;
        await store.updateReturnStatus(sourceId, isReturned: true);
        final before = snapshotDigest(
            (await store.exportSnapshot()) as Map<String, dynamic>);
        await expectLater(
            store.insertGiftEntries(
                [record(received: false, related: sourceId)], [contact]),
            throwsStateError);
        expect(
            snapshotDigest(
                (await store.exportSnapshot()) as Map<String, dynamic>),
            before);
      });

      test('封账或修改所选原礼后过期核对结果无法写入', () async {
        final sourceId = await store.insertGift(record()) as int;
        final source = (await store.getGiftById(sourceId)) as Gift;
        final reviewed = await guard(records: [source]);
        await store.saveGiftPayment(sourceId, 'cash');
        await expectLater(
            store.insertGiftEntries(
                [record(received: false, related: sourceId)], [contact],
                guard: reviewed),
            throwsStateError);
        final next = await guard();
        await store.setBookClosed(book.id!, true);
        await expectLater(
            store.insertGiftEntries([record()], [contact], guard: next),
            throwsStateError);
        expect((await store.getAllGifts() as List<Gift>).length, 1);
      });

      test('编辑提交检查核对版本并保留每笔渠道', () async {
        await store.insertGiftEntries(
            [record(), record(amount: 700).copyWith(paymentMethod: 'cash')],
            [contact, contact]);
        final gifts = (await store.getAllGifts()) as List<Gift>;
        final original = gifts.first;
        final reviewed = await guard(records: [original]);
        await store.updateGiftWithGuest(original.copyWith(amount: 888), contact,
            guard: reviewed);
        await expectLater(
            store.updateGiftWithGuest(original.copyWith(amount: 999), contact,
                guard: reviewed),
            throwsStateError);
        final saved = (await store.getAllGifts()) as List<Gift>;
        expect(saved.map((g) => g.paymentMethod).toSet(), {'cash', 'wechat'});
        expect(saved.singleWhere((g) => g.id == original.id).amount, 888);
      });
    });
  }
}
