import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/database_service_web_indexed.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NativeDatabaseService store;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = NativeDatabaseService.forTesting();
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

  test('Web单次批量提交复用身份并迁移单快照', () async {
    await store.insertGiftEntries([record(0), record(0)], [person(), person()]);
    expect((await store.getAllGuests()).length, 1);
    expect((await store.getAllGifts()).length, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(NativeDatabaseService.snapshotKey), isNotNull);
    final reopened = NativeDatabaseService.forTesting();
    expect((await reopened.getAllGifts()).length, 2);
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
    final second = NativeDatabaseService.forTesting();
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
    final migrated = NativeDatabaseService.forTesting();
    final value = (await migrated.getAllGifts()).single;
    expect(value.relatedRecordId, isNull);
    expect(value.isReturned, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('gifts'), original);
    expect(prefs.getInt('ledger_v5_repaired_links'), 1);
  });
  test('Web删除最高ID后不复用，跨实例旧候选禁止写入', () async {
    final id = await store.insertGuest(person());
    final stale = (await store.getGuestById(id))!;
    final empty = await NativeDatabaseService.forTesting().exportSnapshot();
    final second = NativeDatabaseService.forTesting();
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
    final migrated = NativeDatabaseService.forTesting();
    expect(await migrated.insertGuest(person()), 25);
    final snapshot = normalizeSnapshot(await migrated.exportSnapshot());
    expect((snapshot['nextIds'] as Map)['guests'], 26);
  });
}
