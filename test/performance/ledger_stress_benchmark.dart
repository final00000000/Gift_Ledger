import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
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
