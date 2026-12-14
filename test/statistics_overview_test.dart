import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/database_service_native.dart';
import 'package:gift_ledger/models/ledger/statistics_overview.dart';
import 'package:gift_ledger/screens/statistics_screen.dart';
import 'package:gift_ledger/widgets/chart_widgets.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'ledger/storage_test_support.dart';

class OverviewOnlyStorage
    implements StatisticsStorage, StatisticsOverviewStorage {
  final listeners = <VoidCallback>[];
  final requests = <(int?, String?)>[];

  @override
  void addListener(VoidCallback listener) => listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => listeners.remove(listener);

  @override
  Future<List<Gift>> getAllGifts() async => throw StateError('统计页不应读取全量礼金');

  @override
  Future<List<Guest>> getAllGuests() async => throw StateError('统计页不应读取全量联系人');

  @override
  Future<StatisticsOverview> getOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) async {
    requests.add((selectedYear, selectedCategory));
    return StatisticsOverview(
      availableYears: const [2026, 2025],
      selectedYear: selectedYear,
      allTimeRecordCount: 20,
      categories: const [
        StatisticsCategorySummary(
          category: EventTypes.wedding,
          received: 1200,
          sent: 300,
          recordCount: 15,
        ),
      ],
      insights: const [],
      categoryRecordCount: selectedCategory == null ? 0 : 15,
      categoryTotalAmount: selectedCategory == null ? 0 : 1500,
      recentCategoryGifts: const [],
      guestMap: const {},
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Database database;
  late NativeDatabaseService store;

  setUp(() async {
    database = await createLegacyDatabase();
    store = NativeDatabaseService.forTesting(database);
  });

  tearDown(() => database.close());

  test('overview 年份/分类聚合正确，详情只返回最新12条和相关联系人', () async {
    final guestA = await store.insertGuest(
      Guest(name: '甲', relationship: '朋友'),
    );
    final guestB = await store.insertGuest(
      Guest(name: '乙', relationship: '同事'),
    );
    await store.insertGiftsBatch([
      for (var index = 0; index < 20; index++)
        Gift(
          guestId: index.isEven ? guestA : guestB,
          amount: 100 + (index % 3) * 100,
          isReceived: index.isEven,
          eventType: index < 15 ? EventTypes.wedding : EventTypes.birthday,
          date: DateTime(2025, 1, 1).add(Duration(days: index)),
          note: 'overview-$index',
        ),
      Gift(
        guestId: guestA,
        amount: 500,
        isReceived: true,
        eventType: EventTypes.wedding,
        date: DateTime(2024, 12, 31),
      ),
    ]);

    final overview = await store.getStatisticsOverview(
      selectedYear: 2025,
      selectedCategory: EventTypes.wedding,
    );

    expect(overview.availableYears, [2025, 2024]);
    expect(overview.selectedYear, 2025);
    expect(overview.allTimeRecordCount, 21);
    final wedding = overview.categories
        .singleWhere((item) => item.category == EventTypes.wedding);
    expect(wedding.recordCount, 15);
    expect(wedding.received, 1600);
    expect(wedding.sent, 1400);
    expect(overview.categoryRecordCount, 15);
    expect(overview.categoryTotalAmount, 3000);
    expect(overview.recentCategoryGifts, hasLength(12));
    expect(overview.recentCategoryGifts.first.date, DateTime(2025, 1, 15));
    expect(overview.recentCategoryGifts.last.date, DateTime(2025, 1, 4));
    expect(
        overview.recentCategoryGifts.every((gift) =>
            gift.eventType == EventTypes.wedding && gift.date.year == 2025),
        isTrue);
    expect(overview.guestMap.keys.toSet(), {guestA, guestB});
  });

  test('无效年份回退到全部年份，未选分类不装载明细', () async {
    final guestId = await store.insertGuest(
      Guest(name: '甲', relationship: '朋友'),
    );
    await store.insertGift(Gift(
      guestId: guestId,
      amount: 100,
      isReceived: true,
      eventType: EventTypes.wedding,
      date: DateTime(2023, 6, 1),
    ));

    final overview = await store.getStatisticsOverview(
      selectedYear: 2099,
      selectedCategory: null,
    );

    expect(overview.selectedYear, isNull);
    expect(overview.availableYears, [2023]);
    expect(overview.categories.single.recordCount, 1);
    expect(overview.categoryRecordCount, 0);
    expect(overview.categoryTotalAmount, 0);
    expect(overview.recentCategoryGifts, isEmpty);
    expect(overview.guestMap, isEmpty);
  });

  test('月份洞察使用左闭右开边界', () async {
    final guestId = await store.insertGuest(
      Guest(name: '月度联系人', relationship: '朋友'),
    );
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1);
    final lastMonth = DateTime(now.year, now.month - 1, 1);
    await store.insertGiftsBatch([
      Gift(
        guestId: guestId,
        amount: 100,
        isReceived: true,
        eventType: EventTypes.wedding,
        date: lastMonth,
      ),
      Gift(
        guestId: guestId,
        amount: 10,
        isReceived: true,
        eventType: EventTypes.wedding,
        date: thisMonth,
      ),
    ]);

    final overview = await store.getStatisticsOverview(
      selectedYear: null,
      selectedCategory: null,
    );
    expect(overview.insights.first.value, '下降 90.0%');
  });

  test('分类总额复用聚合，并在同日按记录ID倒序限制详情', () async {
    final guestId = await store.insertGuest(
      Guest(name: '同日联系人', relationship: '朋友'),
    );
    await store.insertGiftsBatch([
      for (var index = 0; index < 15; index++)
        Gift(
          guestId: guestId,
          amount: index + 1,
          isReceived: true,
          eventType: EventTypes.birthday,
          date: DateTime(2024, 6, 1),
        ),
    ]);

    final overview = await store.getStatisticsOverview(
      selectedYear: 2024,
      selectedCategory: EventTypes.birthday,
      recentLimit: 12,
    );

    expect(overview.categoryRecordCount, 15);
    expect(overview.categoryTotalAmount, 120);
    expect(overview.recentCategoryGifts, hasLength(12));
    expect(overview.recentCategoryGifts.first.amount, 15);
    expect(overview.recentCategoryGifts.last.amount, 4);
    expect(overview.guestMap.keys, {guestId});
  });

  testWidgets('统计页年份和分类切换只请求聚合接口', (tester) async {
    tester.view.physicalSize = const Size(390, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = OverviewOnlyStorage();
    await tester.pumpWidget(MaterialApp(
      home: StatisticsScreen(storageService: storage),
    ));
    await tester.pumpAndSettle();
    expect(storage.requests, [(null, null)]);

    final yearMenu = tester.widget<AppMenuButton<int>>(
      find.byType(AppMenuButton<int>),
    );
    yearMenu.onSelected(2025);
    await tester.pump(const Duration(milliseconds: 150));
    expect(storage.requests.last, (2025, null));

    final chart =
        tester.widget<SymmetryBarChart>(find.byType(SymmetryBarChart));
    chart.onCategorySelected!(EventTypes.wedding);
    await tester.pump(const Duration(milliseconds: 150));
    expect(storage.requests.last, (2025, EventTypes.wedding));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
