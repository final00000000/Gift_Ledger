import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/ledger/gift_list_page.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/database_service_native.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';
import 'package:gift_ledger/services/ledger/native_ledger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'storage_test_support.dart';

Gift gift(int guestId, {int? bookId, String? stableId}) => Gift(
    guestId: guestId,
    amount: 100,
    isReceived: true,
    eventType: '婚礼',
    date: DateTime(2026, 1, 2),
    eventBookId: bookId,
    stableId: stableId);
Guest guest({String name = '张三', String? stableId}) =>
    Guest(name: name, relationship: '朋友', stableId: stableId);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Database db;
  late NativeDatabaseService store;
  setUp(() async {
    db = await createLegacyDatabase();
    store = NativeDatabaseService.forTesting(db);
  });
  tearDown(() async => db.close());

  test('v4迁移回填持久身份且可读取旧字段', () async {
    await db.close();
    final old = await createLegacyDatabase(migrate: false);
    db = old;
    try {
      await old.insert('guests', {'name': '旧联系人', 'relationship': '亲戚'});
      await upgradeLedgerV5(old);
      final row = (await old.query('guests')).single;
      expect(row['stableId'], isNotEmpty);
      expect(Guest.fromMap(row).aliases, isEmpty);
      final before = row['stableId'];
      expect((await old.query('guests')).single['stableId'], before);
    } finally {
      await old.close();
    }
  });
  test('同名新建分离，选择ID不串账，批内新身份复用', () async {
    await store.saveGiftWithGuest(gift(0), guest());
    await store.saveGiftWithGuest(gift(0), guest());
    final contacts = await store.getAllGuests();
    expect(contacts.length, 2);
    await store.saveGiftWithGuest(gift(0), contacts.last);
    expect((await store.getGiftsByGuest(contacts.last.id!)).length, 2);
    final newGuest = guest(name: '新人物', stableId: 'new-batch-person');
    await store.insertGiftEntries([gift(0), gift(0)], [newGuest, newGuest]);
    expect((await store.getAllGuests()).length, 3);
    expect((await store.getAllGifts()).length, 5);
  });
  test('记录页分页和数据库汇总遵循收支、分类与搜索筛选', () async {
    final first = await store.insertGuest(guest(name: 'Alice'));
    final second = await store.insertGuest(guest(name: 'Bob'));
    for (var index = 0; index < 5; index++) {
      await store.insertGift(Gift(
        guestId: index.isEven ? first : second,
        amount: (index + 1) * 10,
        isReceived: index.isEven,
        eventType: index < 4 ? '婚礼' : '生日',
        date: DateTime(2026, 1, index + 1),
        note: index == 2 ? 'Birthday note' : null,
      ));
    }

    final firstPage = await store.getGiftPage(const GiftListQuery(
      isReceived: true,
      category: '婚礼',
      limit: 2,
    ));
    final secondPage = await store.getGiftPage(const GiftListQuery(
      isReceived: true,
      category: '婚礼',
      offset: 2,
      limit: 2,
      includeSummary: false,
    ));
    expect(firstPage.gifts.map((gift) => gift.id), [3, 1]);
    expect(firstPage.totalCount, 2);
    expect(firstPage.totalAmount, 40);
    expect(secondPage.gifts.map((gift) => gift.id), isEmpty);

    final search = await store.getGiftPage(const GiftListQuery(
      searchQuery: 'alice',
      limit: 10,
    ));
    expect(search.gifts.map((gift) => gift.id), [5, 3, 1]);
    expect(search.totalAmount, 90);
    expect(search.guests.keys, contains(first));
  });
  test('批量中途失败全部回滚', () async {
    final before = snapshotDigest(await store.exportSnapshot());
    await expectLater(
        store.insertGiftEntries(
            [gift(0), gift(0).copyWith(amount: -1)], [guest(), guest()]),
        throwsFormatException);
    expect(snapshotDigest(await store.exportSnapshot()), before);
  });
  test('合并金额和关联守恒，目标字段一次提交', () async {
    final a = await store.insertGuest(guest(name: '甲'));
    final b = await store.insertGuest(guest(name: '乙'));
    final first = await store.insertGift(gift(a));
    final second = await store.insertGift(gift(b).copyWith(isReceived: false));
    final target = (await store.getGuestById(b))!;
    await store.mergeContacts(a, b,
        mergedContact: target.copyWith(aliases: ['甲']));
    await store.linkGiftRecords(first, second);
    final records = await store.getAllGifts();
    expect(records.length, 2);
    expect(records.every((g) => g.guestId == b), isTrue);
    expect(records.fold<double>(0, (s, g) => s + g.amount), 200);
    expect(records.first.relatedRecordId, isNotNull);
    expect((await store.getAllGuests()).single.aliases, ['甲']);
  });
  test('封账在数据层拦截所有写入，核对摘要过期拒绝', () async {
    final who = await store.insertGuest(guest());
    final bookId = await store.insertEventBook(
        EventBook(name: '婚礼', type: '婚礼', date: DateTime(2026)));
    final id = await store.insertGift(gift(who, bookId: bookId));
    final book = (await store.getEventBookById(bookId))!;
    final stale =
        bookReviewDigest(book, await store.getGiftsByEventBook(bookId));
    await store.insertGift(gift(who, bookId: bookId));
    await expectLater(
        store.setBookClosed(bookId, true, expectedBookDigest: stale),
        throwsStateError);
    await store.setBookClosed(bookId, true);
    await store.updateEventBook(book);
    expect((await store.getEventBookById(bookId))!.isClosed, isTrue);
    final record = (await store.getGiftById(id))!;
    for (final action in <Future<dynamic> Function()>[
      () => store.insertGift(gift(who, bookId: bookId)),
      () => store.updateGift(record.copyWith(amount: 150)),
      () => store.deleteGift(id),
      () => store.deleteGuest(who),
      () => store.deleteEventBook(bookId),
      () => store.updateReturnStatus(id, isReturned: true),
      () => store.saveGiftAttachments(id, ['attachment']),
      () => store.saveGiftPayment(id, 'cash'),
    ]) {
      await expectLater(action(), throwsA(isA<DatabaseException>()));
    }
    expect((await store.getGiftsByEventBook(bookId)).length, 2);
    await store.setBookClosed(bookId, false);
    await store.saveGiftPayment(id, 'cash');
    expect((await store.getGiftById(id))!.paymentMethod, 'cash');
  });
  test('快照CAS拒绝过期和损坏输入，不改变现库', () async {
    final before = await store.exportSnapshot();
    await store.insertGuest(guest());
    final current = await store.exportSnapshot();
    await expectLater(store.applyMergedSnapshot(snapshotDigest(before), before),
        throwsStateError);
    final bad = {
      ...current,
      'gifts': [gift(999).copyWith(id: 1, stableId: 'bad').toMap()]
    };
    await expectLater(store.applyMergedSnapshot(snapshotDigest(current), bad),
        throwsFormatException);
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(current));
    await store.applyMergedSnapshot(snapshotDigest(current), current);
    expect((await store.getAllGuests()).length, 1);
  });
  test('附件CAS和编辑新同名联系人原子提交', () async {
    final who = await store.insertGuest(guest());
    final id = await store.insertGift(gift(who));
    await store.saveGiftAttachments(id, ['first'], expectedIds: []);
    await expectLater(
        store.saveGiftAttachments(id, ['second'], expectedIds: []),
        throwsStateError);
    final original = (await store.getGiftById(id))!;
    await store.updateGiftWithGuest(original, guest(stableId: 'new-editor'));
    final edited = (await store.getGiftById(id))!;
    expect(edited.guestId, isNot(who));
    expect(edited.attachmentIds, ['first']);
    expect(edited.stableId, original.stableId);
  });
  test('显式清除nullable字段不会保留旧id或关联', () {
    expect(guest().copyWith(id: 1).copyWith(id: null).id, isNull);
    expect(
        gift(1)
            .copyWith(relatedRecordId: 2)
            .copyWith(relatedRecordId: null)
            .relatedRecordId,
        isNull);
  });
  test('保存并关联同事务，来源封账失败时不留下新记录', () async {
    final who = await store.insertGuest(guest());
    final contact = (await store.getGuestById(who))!;
    final book = await store.insertEventBook(
        EventBook(name: '历史婚礼', type: '婚礼', date: DateTime(2025)));
    final source = await store.insertGift(gift(who, bookId: book));
    await store.setBookClosed(book, true);
    await expectLater(
        store.saveGiftWithGuest(
            gift(who).copyWith(isReceived: false, relatedRecordId: source),
            contact),
        throwsA(isA<DatabaseException>()));
    expect((await store.getAllGifts()).length, 1);
    await store.setBookClosed(book, false);
    await store.saveGiftWithGuest(
        gift(who).copyWith(isReceived: false, relatedRecordId: source),
        contact);
    final records = await store.getAllGifts();
    expect(records.length, 2);
    expect(records.every((g) => g.isReturned && g.relatedRecordId != null),
        isTrue);
  });
  test('原生还礼关联会双向更新，解除时同时清理双方状态', () async {
    final who = await store.insertGuest(guest());
    final receivedId = await store.insertGift(gift(who));
    final sentId =
        await store.insertGift(gift(who).copyWith(isReceived: false));

    await store.updateReturnStatus(receivedId,
        isReturned: true, relatedRecordId: sentId);
    final linkedReceived = (await store.getGiftById(receivedId))!;
    final linkedSent = (await store.getGiftById(sentId))!;
    expect(linkedReceived.relatedRecordId, sentId);
    expect(linkedSent.relatedRecordId, receivedId);
    expect(linkedReceived.isReturned && linkedSent.isReturned, isTrue);

    await store.updateReturnStatus(receivedId, isReturned: false);
    final unlinkedReceived = (await store.getGiftById(receivedId))!;
    final unlinkedSent = (await store.getGiftById(sentId))!;
    expect(unlinkedReceived.relatedRecordId, isNull);
    expect(unlinkedSent.relatedRecordId, isNull);
    expect(unlinkedReceived.isReturned, isFalse);
    expect(unlinkedSent.isReturned, isFalse);
  });
  test('原生还礼关联拒绝错误收送方向和未标记已还状态', () async {
    final who = await store.insertGuest(guest());
    final other = await store.insertGuest(guest(name: '李四'));
    final firstId = await store.insertGift(gift(who));
    final secondId = await store.insertGift(gift(who));
    final wrongContactId =
        await store.insertGift(gift(other).copyWith(isReceived: false));
    await expectLater(
        store.updateReturnStatus(firstId,
            isReturned: true, relatedRecordId: secondId),
        throwsStateError);
    await expectLater(
        store.updateReturnStatus(firstId,
            isReturned: true, relatedRecordId: wrongContactId),
        throwsStateError);
    await expectLater(
        store.updateReturnStatus(firstId,
            isReturned: false, relatedRecordId: secondId),
        throwsStateError);
    expect((await store.getGiftById(firstId))!.relatedRecordId, isNull);
    expect((await store.getGiftById(secondId))!.relatedRecordId, isNull);
  });
  test('快照不能改已封账内容，可原子新增封账活动和关联记录', () async {
    final who = await store.insertGuest(guest());
    final before = await store.exportSnapshot();
    final closedBook = EventBook(
        id: 1,
        stableId: 'imported-book',
        name: '已归档',
        type: '婚礼',
        date: DateTime(2025),
        isClosed: true,
        closedAt: DateTime(2026));
    final imported =
        gift(who, bookId: 1, stableId: 'imported-gift').copyWith(id: 1);
    final next = {
      ...before,
      'eventBooks': [closedBook.toMap()],
      'gifts': [imported.toMap()]
    };
    await store.applyMergedSnapshot(snapshotDigest(before), next);
    final current = await store.exportSnapshot();
    await expectLater(
        store.applyMergedSnapshot(snapshotDigest(current), {
          ...current,
          'gifts': [imported.copyWith(amount: 200).toMap()],
        }),
        throwsStateError);
    expect((await store.getGiftById(1))!.amount, 100);
  });
  test('Native稳定身份不匹配时编辑和批量均零写入', () async {
    final id = await store.insertGuest(guest());
    final current = (await store.getGuestById(id))!;
    final stale = current.copyWith(stableId: 'stale-person');
    final giftId = await store.insertGift(gift(id));
    final existingGift = (await store.getGiftById(giftId))!;
    final before = await store.exportSnapshot();
    await expectLater(store.updateGuest(stale), throwsStateError);
    await expectLater(
        store.insertGiftEntries([gift(id)], [stale]), throwsStateError);
    await expectLater(
        store.updateGift(existingGift.copyWith(stableId: 'stale-gift')),
        throwsStateError);
    await expectLater(
        store.updateGiftWithGuest(
            existingGift.copyWith(stableId: 'stale-gift'), current),
        throwsStateError);
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(before));
  });
}
