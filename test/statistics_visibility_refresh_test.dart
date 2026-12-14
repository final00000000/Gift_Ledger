import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/ledger/statistics_overview.dart';
import 'package:gift_ledger/screens/statistics_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/chart_widgets.dart';

class CountingStatisticsStorage implements StatisticsStorage {
  final listeners = <VoidCallback>[];
  int giftReads = 0;
  int guestReads = 0;

  @override
  void addListener(VoidCallback listener) => listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => listeners.remove(listener);

  @override
  Future<List<Gift>> getAllGifts() async {
    giftReads++;
    return [
      Gift(
        id: 1,
        guestId: 1,
        amount: 100,
        isReceived: true,
        eventType: EventTypes.wedding,
        date: DateTime(2026, 1, 1),
      ),
    ];
  }

  @override
  Future<List<Guest>> getAllGuests() async {
    guestReads++;
    return [Guest(id: 1, name: '联系人', relationship: '朋友')];
  }

  void notifyChanged() {
    for (final listener in List<VoidCallback>.from(listeners)) {
      listener();
    }
  }
}

class ControlledOverviewStorage
    implements StatisticsStorage, StatisticsOverviewStorage {
  final listeners = <VoidCallback>[];
  final requests = <(int?, String?)>[];
  final pending = <Completer<StatisticsOverview>>[];

  @override
  void addListener(VoidCallback listener) => listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => listeners.remove(listener);

  @override
  Future<List<Gift>> getAllGifts() async => throw StateError('统计总览不应退回全量读取');

  @override
  Future<List<Guest>> getAllGuests() async => throw StateError('统计总览不应退回全量读取');

  @override
  Future<StatisticsOverview> getOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) {
    requests.add((selectedYear, selectedCategory));
    if (requests.length == 1) {
      return Future.value(_overview(selectedYear, selectedCategory));
    }
    final completer = Completer<StatisticsOverview>();
    pending.add(completer);
    return completer.future;
  }

  StatisticsOverview _overview(int? year, String? category) {
    return StatisticsOverview(
      availableYears: const [2026, 2025],
      selectedYear: year,
      allTimeRecordCount: 20,
      categories: const [
        StatisticsCategorySummary(
          category: EventTypes.wedding,
          received: 1200,
          sent: 300,
          recordCount: 15,
        ),
        StatisticsCategorySummary(
          category: EventTypes.birthday,
          received: 200,
          sent: 100,
          recordCount: 3,
        ),
      ],
      insights: const [],
      categoryRecordCount: category == EventTypes.wedding ? 15 : 3,
      categoryTotalAmount: category == EventTypes.wedding ? 1500 : 300,
      recentCategoryGifts: const [],
      guestMap: const {},
    );
  }
}

void main() {
  testWidgets('隐藏的统计页暂停全量刷新，返回时只加载最新快照一次', (WidgetTester tester) async {
    var visible = true;
    late StateSetter changeVisibility;
    final storage = CountingStatisticsStorage();

    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) {
          changeVisibility = setState;
          return TickerMode(
            enabled: visible,
            child: StatisticsScreen(storageService: storage),
          );
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(storage.giftReads, 1);
    expect(storage.guestReads, 1);

    changeVisibility(() => visible = false);
    await tester.pumpAndSettle();
    storage.notifyChanged();
    await tester.pump(const Duration(milliseconds: 200));
    expect(storage.giftReads, 1);
    expect(storage.guestReads, 1);
    expect(storage.listeners, isEmpty);

    changeVisibility(() => visible = true);
    await tester.pumpAndSettle();
    expect(storage.giftReads, 2);
    expect(storage.guestReads, 2);
    expect(storage.listeners, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('分类统计请求失败时筛选与旧数据保持一致', (tester) async {
    final security = SecurityService();
    security.unlock();
    addTearDown(security.lock);
    final storage = ControlledOverviewStorage();
    await tester.pumpWidget(MaterialApp(
      home: StatisticsScreen(storageService: storage),
    ));
    await tester.pumpAndSettle();
    final chart = find.byType(SymmetryBarChart);
    expect(tester.widget<SymmetryBarChart>(chart).selectedCategory, isNull);

    await tester.tap(
      find.text(EventTypes.wedding, skipOffstage: false).last,
    );
    await tester.pump();
    expect(storage.requests.last.$2, EventTypes.wedding);
    expect(tester.widget<SymmetryBarChart>(chart).selectedCategory, isNull);

    storage.pending.single.completeError(StateError('模拟统计查询失败'));
    await tester.pumpAndSettle();

    expect(tester.widget<SymmetryBarChart>(chart).selectedCategory, isNull);
    expect(find.text('统计数据加载失败，请下拉刷新重试。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('较新的分类请求完成后忽略较早请求结果', (tester) async {
    final security = SecurityService();
    security.unlock();
    addTearDown(security.lock);
    final storage = ControlledOverviewStorage();
    await tester.pumpWidget(MaterialApp(
      home: StatisticsScreen(storageService: storage),
    ));
    await tester.pumpAndSettle();
    final chart = find.byType(SymmetryBarChart);

    await tester.tap(
      find.text(EventTypes.wedding, skipOffstage: false).last,
    );
    await tester.pump();
    await tester.tap(
      find.text(EventTypes.birthday, skipOffstage: false).last,
    );
    await tester.pump();
    expect(storage.requests.map((request) => request.$2), [
      null,
      EventTypes.wedding,
      EventTypes.birthday,
    ]);

    storage.pending[1].complete(storage._overview(2026, EventTypes.birthday));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();
    storage.pending[0].complete(storage._overview(2026, EventTypes.wedding));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pump();

    expect(
      tester.widget<SymmetryBarChart>(chart).selectedCategory,
      EventTypes.birthday,
    );
    expect(tester.takeException(), isNull);
  });
}
