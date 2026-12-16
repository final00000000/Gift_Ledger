import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/ledger/gift_list_page.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/database_service_web_indexed.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';
import 'package:gift_ledger/services/ledger/web_indexed_storage_api.dart';
import 'fake_indexed_ledger_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NativeDatabaseService store;
  late FakeIndexedLedgerStorage indexed;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    indexed = FakeIndexedLedgerStorage();
    store = NativeDatabaseService.forTesting(indexedStorage: indexed);
  });
  Guest person() =>
      Guest(name: '同名', relationship: '朋友', stableId: 'batch-person');
  Gift record(int id, {int? book}) => Gift(
      guestId: id,
      amount: 100,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026),
      eventBookId: book);

  test('Web统计概览游标聚合并只返回相关联系人', () async {
    final guestA = await store.insertGuest(
      Guest(name: '甲', relationship: '朋友', stableId: 'overview-a'),
    );
    final guestB = await store.insertGuest(
      Guest(name: '乙', relationship: '同事', stableId: 'overview-b'),
    );
    await store.insertGiftsBatch([
      for (var index = 0; index < 20; index++)
        Gift(
          guestId: index.isEven ? guestA : guestB,
          amount: 100 + (index % 3) * 100,
          isReceived: index.isEven,
          eventType: index < 15 ? '婚礼' : '生日',
          date: DateTime(2025, 1, 1).add(Duration(days: index)),
        ),
      Gift(
        guestId: guestA,
        amount: 500,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(2024, 12, 31),
      ),
    ]);

    indexed.readAllCollections.clear();
    indexed.scanGiftsCallCount = 0;
    final overview = await store.getStatisticsOverview(
      selectedYear: 2025,
      selectedCategory: '婚礼',
    );

    expect(indexed.scanGiftsCallCount, 1);
    expect(indexed.readAllCollections, isNot(contains('gifts')));
    expect(overview.availableYears, [2025, 2024]);
    expect(overview.allTimeRecordCount, 21);
    expect(overview.categoryRecordCount, 15);
    expect(overview.categoryTotalAmount, 3000);
    expect(overview.recentCategoryGifts, hasLength(12));
    expect(overview.recentCategoryGifts.first.date, DateTime(2025, 1, 15));
    expect(overview.recentCategoryGifts.last.date, DateTime(2025, 1, 4));
    expect(overview.guestMap.keys.toSet(), {guestA, guestB});
    expect(
      overview.insights.singleWhere((item) => item.title == '最常往来联系人').value,
      '甲',
    );
  });

  test('Web单次批量提交复用身份并迁移单快照', () async {
    await store.insertGiftEntries([record(0), record(0)], [person(), person()]);
    expect((await store.getAllGuests()).length, 1);
    expect((await store.getAllGifts()).length, 2);
    expect((await indexed.readMetadata()).migrationComplete, isTrue);
    final reopened = NativeDatabaseService.forTesting(indexedStorage: indexed);
    expect((await reopened.getAllGifts()).length, 2);
  });
  test('普通增量写入不会重新读取完整联系人或活动集合', () async {
    await store.insertGuest(person());
    final reads = indexed.readAllCallCount;
    await store.insertGuest(Guest(name: '第二人', relationship: '朋友'));
    expect(indexed.readAllCallCount, reads);
    expect((await store.getAllGuests()).length, 2);
  });
  test('Web分页返回最新日期、汇总和当前页联系人', () async {
    final guestId = await store.insertGuest(person());
    await store.insertGiftsBatch([
      record(guestId).copyWith(date: DateTime(2025, 1, 1)),
      record(guestId).copyWith(date: DateTime(2026, 1, 1)),
      record(guestId).copyWith(date: DateTime(2024, 1, 1)),
    ]);
    final page = await store.getGiftPage(const GiftListQuery(limit: 2));
    expect(page.gifts.map((gift) => gift.date.year), [2026, 2025]);
    expect(page.gifts, hasLength(2));
    expect(page.totalCount, 3);
    expect(page.totalAmount, 300);
    expect(page.guests.keys, [guestId]);
    final recent = await store.getRecentGifts(limit: 2);
    expect(recent.map((gift) => gift.date.year), [2026, 2025]);
  });
  test('Web并发提交串行化，失败不留下联系人或记录', () async {
    final before = await store.exportSnapshot();
    await expectLater(
        store.insertGiftEntries([record(0).copyWith(amount: -1)], [person()]),
        throwsFormatException);
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(before));
    await Future.wait(List.generate(10,
        (i) => store.insertGuest(Guest(name: '联系人$i', relationship: '朋友'))));
    expect((await store.getAllGuests()).length, 10);
    expect((await store.getAllGuests()).map((g) => g.id).toSet().length, 10);
  });
  test('Web封账与过期快照行为和Native一致', () async {
    final who = await store.insertGuest(person());
    final book = await store.insertEventBook(
        EventBook(name: '婚礼', type: '婚礼', date: DateTime(2026)));
    final id = await store.insertGift(record(who, book: book));
    final old = await store.exportSnapshot();
    final staleBook = (await store.getEventBookById(book))!;
    await store.setBookClosed(book, true);
    await store.updateEventBook(staleBook);
    expect((await store.getEventBookById(book))!.isClosed, isTrue);
    await expectLater(store.deleteGift(id), throwsStateError);
    await expectLater(store.saveGiftPayment(id, 'cash'), throwsStateError);
    await expectLater(
        store.applyMergedSnapshot(snapshotDigest(old), old), throwsStateError);
    expect((await store.getAllGifts()).length, 1);
    await store.setBookClosed(book, false);
    await store.saveGiftAttachments(id, ['first'], expectedIds: []);
    await expectLater(
        store.saveGiftAttachments(id, ['second'], expectedIds: []),
        throwsStateError);
  });
  test('两个Web实例交错写入不会覆盖，过期CAS拒绝', () async {
    final second = NativeDatabaseService.forTesting(indexedStorage: indexed);
    await store.exportSnapshot();
    final before = await second.exportSnapshot();
    await store.insertGuest(Guest(name: '先写', relationship: '朋友'));
    await second.insertGuest(Guest(name: '后写', relationship: '朋友'));
    final all = await store.exportSnapshot();
    expect(snapshotRows(all, 'guests').length, 2);
    await expectLater(
        second.applyMergedSnapshot(snapshotDigest(before), before),
        throwsStateError);
  });
  test('旧Web断链迁移保留已还状态和原JSON', () async {
    final oldGift =
        record(1).copyWith(id: 1, relatedRecordId: 99, isReturned: true);
    final original = jsonEncode([oldGift.toMap()]);
    SharedPreferences.setMockInitialValues({
      'guests': jsonEncode([person().copyWith(id: 1).toMap()]),
      'gifts': original,
      'event_books': '[]',
    });
    indexed = FakeIndexedLedgerStorage();
    final migrated = NativeDatabaseService.forTesting(indexedStorage: indexed);
    final value = (await migrated.getAllGifts()).single;
    expect(value.relatedRecordId, isNull);
    expect(value.isReturned, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gifts'), original);
    expect(prefs.getInt('ledger_v5_repaired_links'), 1);
  });
  test('旧ledger_snapshot_v5缺少stableId时保留数据并补齐身份', () async {
    final oldGuest = person().copyWith(id: 1).toMap()..remove('stableId');
    final oldGift = record(1).copyWith(id: 1).toMap()..remove('stableId');
    final original = jsonEncode({
      'version': 3,
      'guests': [oldGuest],
      'eventBooks': <Map<String, dynamic>>[],
      'gifts': [oldGift],
      'nextIds': {'guests': 2, 'eventBooks': 1, 'gifts': 2},
    });
    SharedPreferences.setMockInitialValues({
      NativeDatabaseService.snapshotKey: original,
    });
    indexed = FakeIndexedLedgerStorage();
    final migrated = NativeDatabaseService.forTesting(indexedStorage: indexed);

    final gifts = await migrated.getAllGifts();
    expect(gifts, hasLength(1));
    expect(gifts.single.amount, 100);
    expect(gifts.single.stableId, isNotEmpty);
    expect((await migrated.getAllGuests()).single.name, '同名');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(NativeDatabaseService.snapshotKey), original);
    expect((await indexed.readMetadata()).migrationComplete, isTrue);
  });
  test('Web删除最高ID后不复用，跨实例旧候选禁止写入', () async {
    final id = await store.insertGuest(person());
    final stale = (await store.getGuestById(id))!;
    final empty = await store.exportSnapshot();
    final second = NativeDatabaseService.forTesting(indexedStorage: indexed);
    await second.deleteGuest(id);
    final newId =
        await second.insertGuest(Guest(name: '新人', relationship: '朋友'));
    expect(newId, greaterThan(id));
    final before = await second.exportSnapshot();
    await expectLater(
        store.insertGiftEntries([record(id)], [stale]), throwsStateError);
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(before));
    await store
        .applyMergedSnapshot(snapshotDigest(before), {...empty, 'guests': []});
    final afterRestore =
        await store.insertGuest(Guest(name: '恢复之后', relationship: '朋友'));
    expect(afterRestore, greaterThan(newId));
  });
  test('Web旧对象stableId不匹配时编辑批量和合并全部拒绝', () async {
    final id = await store.insertGuest(person());
    final current = (await store.getGuestById(id))!;
    final stale = current.copyWith(stableId: 'stale-identity');
    final other =
        await store.insertGuest(Guest(name: '另一人', relationship: '朋友'));
    final before = await store.exportSnapshot();
    await expectLater(store.updateGuest(stale), throwsStateError);
    await expectLater(
        store.insertGiftEntries([record(id)], [stale]), throwsStateError);
    await expectLater(
        store.mergeContacts(id, other,
            expectedSourceStableId: 'stale-identity'),
        throwsStateError);
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(before));
  });
  test('Web迁移保留历史nextId，备份规范化保留高水位', () async {
    SharedPreferences.setMockInitialValues({
      'guests': '[]',
      'event_books': '[]',
      'gifts': '[]',
      'next_guest_id': 25
    });
    indexed = FakeIndexedLedgerStorage();
    final migrated = NativeDatabaseService.forTesting(indexedStorage: indexed);
    expect(await migrated.insertGuest(person()), 25);
    final snapshot = normalizeSnapshot(await migrated.exportSnapshot());
    expect((snapshot['nextIds'] as Map)['guests'], 26);
  });

  test('IndexedDB存储边界支持原子迁移、索引分页和revision CAS', () async {
    final indexed = FakeIndexedLedgerStorage();
    await indexed.open();
    expect((await indexed.readMetadata()).migrationComplete, isFalse);

    final source = {
      'guests': [
        {'id': 1, 'name': '甲'},
        {'id': 2, 'name': '乙'},
      ],
      'eventBooks': <Map<String, dynamic>>[],
      'gifts': [
        _indexedGift(1, 1, '2026-01-01T00:00:00.000', 100),
        _indexedGift(2, 1, '2026-02-01T00:00:00.000', 200),
        _indexedGift(3, 2, '2026-03-01T00:00:00.000', 300),
      ],
      'nextIds': {'guests': 3, 'eventBooks': 1, 'gifts': 4},
    };
    await indexed.importSnapshot(source, expectedRevision: 0);
    expect((await indexed.readMetadata()).migrationComplete, isTrue);
    expect((await indexed.readAll('gifts')).length, 3);

    final page = await indexed.readGiftPage(const WebGiftPageQuery(
      offset: 1,
      limit: 1,
      isReceived: true,
      guestNames: {1: '张三', 2: '李四'},
      includeSummary: false,
    ));
    expect(page.rows.single['id'], 2);
    expect(page.totalCount, 0);
    expect((await indexed.readByIndex('gifts', 'byGuestId', 1)).length, 2);

    await expectLater(
      indexed.importSnapshot(source, expectedRevision: 0),
      throwsStateError,
    );
    expect((await indexed.readAll('gifts')).length, 3);
    await indexed.applyChanges(
      expectedRevision: 1,
      upserts: {
        'gifts': [_indexedGift(4, 1, '2026-04-01T00:00:00.000', 400)],
      },
      deletes: const {
        'gifts': [1]
      },
      nextIds: const {'guests': 3, 'eventBooks': 1, 'gifts': 5},
    );
    expect((await indexed.readMetadata()).revision, 2);
    expect((await indexed.readById('gifts', 1)), isNull);
    expect((await indexed.readById('gifts', 4))!['amount'], 400);
    await expectLater(
      indexed.applyChanges(
        expectedRevision: 1,
        upserts: const {},
        deletes: const {},
        nextIds: const {'guests': 3, 'eventBooks': 1, 'gifts': 5},
      ),
      throwsStateError,
    );
  });

  test('删除记录会修复反向单向关联而不留下断链', () async {
    final guestId = await store.insertGuest(person());
    final firstId = await store.insertGift(record(guestId));
    final secondId = await store.insertGift(record(guestId));
    final metadata = await indexed.readMetadata();
    await indexed.applyChanges(
      expectedRevision: metadata.revision,
      upserts: {
        'gifts': [
          {
            ...(await indexed.readById('gifts', secondId))!,
            'relatedRecordId': firstId
          }
        ],
      },
      deletes: const {},
      nextIds: metadata.nextIds,
    );

    await store.deleteGift(firstId);

    final survivor = (await store.getGiftById(secondId))!;
    expect(survivor.relatedRecordId, isNull);
    expect(survivor.isReturned, isFalse);
  });

  test('Web还礼关联双向更新和解除状态保持对称', () async {
    final guestId = await store.insertGuest(person());
    final receivedId = await store.insertGift(record(guestId));
    final sentId =
        await store.insertGift(record(guestId).copyWith(isReceived: false));

    await store.updateReturnStatus(receivedId,
        isReturned: true, relatedRecordId: sentId);
    expect((await store.getGiftById(receivedId))!.relatedRecordId, sentId);
    expect((await store.getGiftById(sentId))!.relatedRecordId, receivedId);
    expect((await store.getGiftById(receivedId))!.isReturned, isTrue);
    expect((await store.getGiftById(sentId))!.isReturned, isTrue);

    await store.updateReturnStatus(receivedId, isReturned: false);
    expect((await store.getGiftById(receivedId))!.relatedRecordId, isNull);
    expect((await store.getGiftById(sentId))!.relatedRecordId, isNull);
    expect((await store.getGiftById(receivedId))!.isReturned, isFalse);
    expect((await store.getGiftById(sentId))!.isReturned, isFalse);
  });

  test('解除Web单向旧关联时不清理指向第三条记录的关系', () async {
    final guestId = await store.insertGuest(person());
    final firstId = await store.insertGift(record(guestId));
    final secondId = await store.insertGift(record(guestId));
    final thirdId = await store.insertGift(record(guestId));
    final metadata = await indexed.readMetadata();
    await indexed.applyChanges(
      expectedRevision: metadata.revision,
      upserts: {
        'gifts': [
          {
            ...(await indexed.readById('gifts', firstId))!,
            'relatedRecordId': secondId
          },
          {
            ...(await indexed.readById('gifts', secondId))!,
            'relatedRecordId': thirdId,
            'isReturned': 1
          },
        ],
      },
      deletes: const {},
      nextIds: metadata.nextIds,
    );

    await store.updateReturnStatus(firstId, isReturned: false);

    expect((await store.getGiftById(firstId))!.relatedRecordId, isNull);
    final unrelated = (await store.getGiftById(secondId))!;
    expect(unrelated.relatedRecordId, thirdId);
    expect(unrelated.isReturned, isTrue);
  });

  test('同一批记录不能重复关联同一条原礼', () async {
    final guestId = await store.insertGuest(person());
    final sourceId = await store.insertGift(record(guestId));
    final before = await store.exportSnapshot();
    await expectLater(
      store.insertGiftEntries(
        [
          record(guestId)
              .copyWith(isReceived: false, relatedRecordId: sourceId),
          record(guestId)
              .copyWith(isReceived: false, relatedRecordId: sourceId),
        ],
        [person().copyWith(id: guestId), person().copyWith(id: guestId)],
      ),
      throwsStateError,
    );
    expect(
        snapshotDigest(await store.exportSnapshot()), snapshotDigest(before));
  });
}

Map<String, dynamic> _indexedGift(
  int id,
  int guestId,
  String date,
  double amount,
) =>
    {
      'id': id,
      'guestId': guestId,
      'date': date,
      'amount': amount,
      'isReceived': 1,
      'eventType': '婚礼',
      'eventBookId': null,
      'relatedRecordId': null,
      'note': null,
    };
