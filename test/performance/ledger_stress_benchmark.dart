import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/ledger/gift_list_page.dart';
import 'package:gift_ledger/services/database_service_native.dart';
import 'package:gift_ledger/services/record_list_computation_service.dart';
import 'package:gift_ledger/services/statistics_computation_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../tool/performance/benchmark_fixtures.dart';
import 'benchmark_measurements.dart';

// 显式运行此文件，不加入常规 *_test.dart 测试发现。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Directory? databaseDirectory;
  Database? database;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    databaseDirectory =
        await Directory.systemTemp.createTemp('gift_ledger_perf_');
    await databaseFactory.setDatabasesPath(databaseDirectory!.path);
    // 调用真实服务创建表和索引，路径仅指向本次临时目录。
    database = await nativeDb.database;
    expect(database!.path.startsWith(databaseDirectory!.path), isTrue);
  });

  tearDownAll(() async {
    await database?.close();
    // 仅清理本次创建的随机临时目录，不访问用户账本。
    await databaseDirectory?.delete(recursive: true);
  });

  for (final size in [1000, 10000, 50000]) {
    test('记录计算与 SQLite 压测：$size 条', () async {
      final fixture = BenchmarkFixture(size);
      _benchmarkComputation(fixture);
      await _benchmarkDatabase(database!, fixture);
    }, timeout: const Timeout(Duration(seconds: 55)));
  }

  test('SQLite分页与聚合百万条压力测试', () async {
    const size = 1000000;
    final db = database!;
    await db.delete('gifts');
    await db.delete('guests');
    final guestId = await db.insert('guests', {
      'name': '百万行虚构联系人',
      'relationship': '朋友',
      'stableId': 'perf-million-guest',
    });

    final writeWatch = Stopwatch()..start();
    await _seedMillionRows(db, guestId, size);
    writeWatch.stop();

    final page = await _measureStressQuery(() => nativeDb.getGiftPage(
          const GiftListQuery(limit: 100),
        ));
    final pageOnly = await _measureStressQuery(() => nativeDb.getGiftPage(
          const GiftListQuery(limit: 100, includeSummary: false),
        ));
    final recent =
        await _measureStressQuery(() => nativeDb.getRecentGifts(limit: 20));
    final yearly =
        await _measureStressQuery(() => nativeDb.getYearlyStats(2024));
    var expectedCategoryCount = 0;
    var expectedCategoryAmount = 0.0;
    for (var index = 0; index < size; index++) {
      if (EventTypes.all[index % EventTypes.all.length] == EventTypes.wedding) {
        expectedCategoryCount++;
        expectedCategoryAmount += ((index % 100) + 1) * 10.0;
      }
    }
    final overview =
        await _measureStressQuery(() => nativeDb.getStatisticsOverview(
              selectedYear: 2024,
              selectedCategory: EventTypes.wedding,
            ));
    final plan = await db.rawQuery('''
      EXPLAIN QUERY PLAN
      SELECT SUM(amount), COUNT(*) FROM gifts WHERE date >= ? AND date < ?
    ''', ['2024-01-01T00:00:00.000', '2025-01-01T00:00:00.000']);
    final pagePlan = await db.rawQuery('''
      EXPLAIN QUERY PLAN SELECT * FROM gifts ORDER BY date DESC, id DESC LIMIT 100
    ''');
    final amountPlan = await db.rawQuery('''
      EXPLAIN QUERY PLAN
      SELECT amount, COUNT(*), MAX(date), MAX(id) FROM gifts GROUP BY amount
    ''');
    final guestPlan = await db.rawQuery('''
      EXPLAIN QUERY PLAN
      SELECT guestId, COUNT(*), MAX(date), MAX(id) FROM gifts GROUP BY guestId
    ''');
    final categoryPlan = await db.rawQuery('''
      EXPLAIN QUERY PLAN
      SELECT eventType, SUM(amount), COUNT(*) FROM gifts
      WHERE date >= ? AND date < ? GROUP BY eventType
    ''', ['2024-01-01T00:00:00.000', '2025-01-01T00:00:00.000']);
    expect(
      pagePlan.map((row) => row['detail']).join(' '),
      isNot(contains('USE TEMP B-TREE FOR ORDER BY')),
    );
    expect(
      amountPlan.map((row) => row['detail']).join(' '),
      contains('idx_gifts_amount_stats'),
    );
    expect(
      guestPlan.map((row) => row['detail']).join(' '),
      contains('idx_gifts_guest_stats'),
    );
    expect(
      categoryPlan.map((row) => row['detail']).join(' '),
      contains('COVERING INDEX idx_gifts_date_stats'),
    );
    expect(page.value.totalCount, size);
    expect(page.value.gifts, hasLength(100));
    expect(recent.value, hasLength(20));
    expect(yearly.value['count'], size.toDouble());
    expect(overview.value.allTimeRecordCount, size);
    expect(overview.value.selectedYear, 2024);
    expect(overview.value.categoryRecordCount, expectedCategoryCount);
    expect(overview.value.categoryTotalAmount, expectedCategoryAmount);
    expect(overview.value.recentCategoryGifts, hasLength(12));
    expect(
      overview.value.recentCategoryGifts
          .every((gift) => gift.eventType == EventTypes.wedding),
      isTrue,
    );
    emitBenchmark('sqlite_million', size, {
      'batch_insert_transaction_ms': writeWatch.elapsedMicroseconds / 1000,
      'fixture_seed_mode': 'sqlite_set_based_generated_rows',
      'filtered_page_with_summary': page.summary,
      'filtered_page_only': pageOnly.summary,
      'recent_20': recent.summary,
      'yearly_aggregate': yearly.summary,
      'statistics_overview': overview.summary,
      'statistics_category_count': overview.value.categoryRecordCount,
      'statistics_category_amount': overview.value.categoryTotalAmount,
      'statistics_detail_count': overview.value.recentCategoryGifts.length,
      'yearly_query_plan': plan.map((row) => row['detail']).toList(),
      'page_query_plan': pagePlan.map((row) => row['detail']).toList(),
      'common_amount_query_plan':
          amountPlan.map((row) => row['detail']).toList(),
      'frequent_contact_query_plan':
          guestPlan.map((row) => row['detail']).toList(),
      'category_summary_query_plan':
          categoryPlan.map((row) => row['detail']).toList(),
      'page_size': page.value.gifts.length,
      'full_table_decode_skipped': true,
    });
  }, timeout: const Timeout(Duration(minutes: 10)));
}

Future<void> _seedMillionRows(Database database, int guestId, int count) async {
  // 在临时库中用 SQLite 生成虚构记录，避免 Dart 对象造数成为压测瓶颈。
  await database.transaction((transaction) async {
    await transaction.execute('''
      WITH digits(value) AS (
        VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)
      ), numbers(number) AS (
        SELECT a.value + b.value * 10 + c.value * 100 +
          d.value * 1000 + e.value * 10000 + f.value * 100000
        FROM digits a CROSS JOIN digits b CROSS JOIN digits c
        CROSS JOIN digits d CROSS JOIN digits e CROSS JOIN digits f
      )
      INSERT INTO gifts (
        guestId, amount, isReceived, eventType, date, note,
        relatedRecordId, isReturned, returnDueDate, remindedCount,
        stableId, paymentMethod, attachmentIds
      )
      SELECT ?, ((number % 100) + 1) * 10.0,
        CASE WHEN number % 2 = 0 THEN 1 ELSE 0 END,
        CASE number % 7
          WHEN 0 THEN '婚礼' WHEN 1 THEN '满月' WHEN 2 THEN '乔迁'
          WHEN 3 THEN '生日' WHEN 4 THEN '丧事' WHEN 5 THEN '过年'
          ELSE '其他' END,
        printf('2024-%02d-%02dT00:00:00.000',
          (number % 12) + 1, (number % 27) + 1),
        NULL, NULL, 0, NULL, 0, printf('perf-million-%d', number),
        'unknown', '[]'
      FROM numbers WHERE number < ?
    ''', [guestId, count]);
  });
}

Future<BenchmarkMeasurement<T>> _measureStressQuery<T>(
  Future<T> Function() operation,
) async {
  await operation();
  final samples = <int>[];
  late T value;
  for (var index = 0; index < 3; index++) {
    final watch = Stopwatch()..start();
    value = await operation();
    watch.stop();
    samples.add(watch.elapsedMicroseconds);
  }
  return BenchmarkMeasurement(value, samples);
}

void _benchmarkComputation(BenchmarkFixture fixture) {
  const records = RecordListComputationService();
  const statistics = StatisticsComputationService();
  final initial = measureSync(() => records.buildSnapshot(
        gifts: fixture.gifts,
        guests: fixture.guests,
        isReceived: null,
        selectedCategory: 'all',
        searchQuery: '',
      ));
  final search = measureSync(() => records.buildSnapshot(
        gifts: fixture.gifts,
        guests: fixture.guests,
        isReceived: null,
        selectedCategory: 'all',
        searchQuery: '备注 1',
      ));
  final snapshot = measureSync(() => statistics.buildSnapshot(
        gifts: fixture.gifts,
        guests: fixture.guests,
        selectedYear: 2024,
      ));

  expect(initial.value.filteredCount, fixture.gifts.length);
  expect(search.value.filteredCount,
      fixture.gifts.where((gift) => gift.note!.contains('备注 1')).length);
  expect(snapshot.value.yearFilteredGifts,
      everyElement(predicate<Gift>((gift) => gift.date.year == 2024)));
  emitBenchmark('computation', fixture.gifts.length, {
    'initial_snapshot': initial.summary,
    'search_snapshot': search.summary,
    'statistics_snapshot': snapshot.summary,
  });
}

Future<void> _benchmarkDatabase(
  Database database,
  BenchmarkFixture fixture,
) async {
  await database.delete('gifts');
  await database.delete('guests');
  final guests = database.batch();
  for (final guest in fixture.guests) {
    guests.insert('guests', guest.toMap());
  }
  await guests.commit(noResult: true);

  final watch = Stopwatch()..start();
  await nativeDb.insertGiftsBatch(fixture.gifts);
  watch.stop();
  final batchMilliseconds = watch.elapsedMicroseconds / 1000;
  final all = await measureAsync(nativeDb.getAllGifts);
  final recent = await measureAsync(() => nativeDb.getRecentGifts(limit: 20));
  final yearly = await measureAsync(() => nativeDb.getYearlyStats(2024));
  final guest = await measureAsync(() => nativeDb.getGiftsByGuest(1));

  expect(all.value.length, fixture.gifts.length);
  expect(recent.value.length, 20);
  expect(recent.value.first.id, fixture.gifts.length);
  expect(yearly.value['count'],
      fixture.gifts.where((gift) => gift.date.year == 2024).length);
  expect(guest.value.length,
      fixture.gifts.where((gift) => gift.guestId == 1).length);
  emitBenchmark('sqlite', fixture.gifts.length, {
    'batch_insert_once_ms': batchMilliseconds,
    'read_all_and_decode': all.summary,
    'recent_20_and_decode': recent.summary,
    'yearly_aggregate': yearly.summary,
    'single_guest_and_decode': guest.summary,
  });
}
