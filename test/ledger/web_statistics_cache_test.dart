import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/database_service_web_indexed.dart';

import 'fake_indexed_ledger_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeIndexedLedgerStorage indexed;
  late NativeDatabaseService store;
  late DateTime clock;
  const selectedYear = 2026;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    indexed = FakeIndexedLedgerStorage();
    clock = DateTime(2026, 12, 18);
    store = NativeDatabaseService.forTesting(
      indexedStorage: indexed,
      statisticsClockForTesting: () => clock,
    );
    final guestId = await store.insertGuest(
      Guest(name: '统计联系人', relationship: '朋友'),
    );
    final guest = (await store.getAllGuests()).single;
    expect(guest.id, guestId);
    await store.insertGiftEntries([
      Gift(
        guestId: guestId,
        amount: 500,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(selectedYear, 1, 2),
      ),
    ], [
      guest
    ]);
    indexed.scanGiftsCallCount = 0;
  });

  test('相同账本版本和筛选复用统计结果', () async {
    final first = await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: '婚礼',
    );
    final second = await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: '婚礼',
    );

    expect(indexed.scanGiftsCallCount, 1);
    expect(identical(second, first), isTrue);
  });

  test('并发相同查询共用一次统计扫描', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    indexed.scanGiftsHandler = (visit) async {
      if (!entered.isCompleted) entered.complete();
      await release.future;
      await indexed.scanGiftsImmediately(visit);
    };

    final first = store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    await entered.future;
    final second = store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    release.complete();
    final results = await Future.wait([first, second]);

    expect(indexed.scanGiftsCallCount, 1);
    expect(identical(results[0], results[1]), isTrue);
  });

  test('跨标签页写入后重算且扫描期间版本变化不污染新缓存', () async {
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    final other = NativeDatabaseService.forTesting(indexedStorage: indexed);
    final entered = Completer<void>();
    final release = Completer<void>();
    indexed.scanGiftsHandler = (visit) async {
      if (!entered.isCompleted) entered.complete();
      await release.future;
      await indexed.scanGiftsImmediately(visit);
    };

    final staleScan = store.getStatisticsOverview(
      selectedYear: 2025,
      selectedCategory: null,
    );
    await entered.future;
    await other.insertGuest(
      Guest(name: '另一个标签页', relationship: '同事'),
    );
    release.complete();
    await staleScan;
    indexed.scanGiftsHandler = null;
    await store.getStatisticsOverview(
      selectedYear: 2025,
      selectedCategory: null,
    );

    expect(indexed.scanGiftsCallCount, 3);
  });

  test('本地账本写入后重新计算统计', () async {
    final guest = (await store.getAllGuests()).single;
    final guestId = guest.id!;
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    await store.insertGiftEntries([
      Gift(
        guestId: guestId,
        amount: 200,
        isReceived: false,
        eventType: '生日',
        date: DateTime(selectedYear, 2, 3),
      ),
    ], [
      guest
    ]);
    final overview = await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );

    expect(indexed.scanGiftsCallCount, 2);
    expect(overview.allTimeRecordCount, 2);
  });

  test('查询参数差异不会共用缓存', () async {
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: '婚礼',
    );
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: '婚礼',
      recentLimit: 4,
    );

    expect(indexed.scanGiftsCallCount, 3);
  });

  test('缓存有界并淘汰最早的查询结果', () async {
    for (var year = 2000; year < 2009; year++) {
      await store.getStatisticsOverview(
        selectedYear: year,
        selectedCategory: null,
      );
    }
    await store.getStatisticsOverview(
      selectedYear: 2000,
      selectedCategory: null,
    );

    expect(indexed.scanGiftsCallCount, 10);
  });

  test('跨月后重新计算月度洞察', () async {
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );
    clock = DateTime(2027, 1, 1);
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );

    expect(indexed.scanGiftsCallCount, 2);
  });

  test('扫描失败不缓存并允许重试', () async {
    indexed.scanGiftsHandler = (_) async => throw StateError('temporary');
    await expectLater(
      store.getStatisticsOverview(
        selectedYear: selectedYear,
        selectedCategory: null,
      ),
      throwsStateError,
    );
    indexed.scanGiftsHandler = null;
    await store.getStatisticsOverview(
      selectedYear: selectedYear,
      selectedCategory: null,
    );

    expect(indexed.scanGiftsCallCount, 2);
  });
}
