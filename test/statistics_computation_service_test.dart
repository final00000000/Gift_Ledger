import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/statistics_computation_service.dart';

void main() {
  const service = StatisticsComputationService();

  group('StatisticsComputationService.buildSnapshot', () {
    test('空数据返回默认洞察', () {
      final snapshot = service.buildSnapshot(
        gifts: [],
        guests: [],
        selectedYear: null,
      );

      expect(snapshot.allGifts, isEmpty);
      expect(snapshot.guestMap, isEmpty);
      expect(snapshot.availableYears, isEmpty);
      expect(snapshot.selectedYear, isNull);
      expect(snapshot.yearFilteredGifts, isEmpty);
      expect(snapshot.insights, hasLength(1));
      expect(snapshot.insights.first.title, '开始记录');
    });

    test('正确构建 guestMap', () {
      final guests = [
        Guest(id: 1, name: '张三', relationship: '朋友'),
        Guest(id: 2, name: '李四', relationship: '同事'),
      ];
      final snapshot = service.buildSnapshot(
        gifts: [],
        guests: guests,
        selectedYear: null,
      );

      expect(snapshot.guestMap[1]!.name, '张三');
      expect(snapshot.guestMap[2]!.name, '李四');
    });

    test('availableYears 降序排列', () {
      final gifts = [
        Gift(
            id: 1,
            guestId: 1,
            amount: 100,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2023, 1, 1)),
        Gift(
            id: 2,
            guestId: 1,
            amount: 200,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2025, 1, 1)),
        Gift(
            id: 3,
            guestId: 1,
            amount: 300,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2024, 1, 1)),
      ];
      final snapshot = service.buildSnapshot(
        gifts: gifts,
        guests: [],
        selectedYear: null,
      );

      expect(snapshot.availableYears, [2025, 2024, 2023]);
    });

    test('selectedYear 过滤生效', () {
      final gifts = [
        Gift(
            id: 1,
            guestId: 1,
            amount: 100,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2023, 6, 1)),
        Gift(
            id: 2,
            guestId: 1,
            amount: 200,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2024, 6, 1)),
      ];
      final snapshot = service.buildSnapshot(
        gifts: gifts,
        guests: [],
        selectedYear: 2023,
      );

      expect(snapshot.selectedYear, 2023);
      expect(snapshot.yearFilteredGifts, hasLength(1));
      expect(snapshot.yearFilteredGifts.first.amount, 100);
    });

    test('上月最后一刻不会被错算为本月收礼', () {
      final now = DateTime.now();
      final thisMonth = DateTime(now.year, now.month, 1);
      final lastMonth = DateTime(now.year, now.month - 1, 1);
      final lastMonthLastMoment = thisMonth.subtract(
        const Duration(microseconds: 1),
      );
      final snapshot = service.buildSnapshot(
        gifts: [
          Gift(
            id: 1,
            guestId: 1,
            amount: 1009,
            isReceived: true,
            eventType: '婚礼',
            date: lastMonth,
          ),
          Gift(
            id: 2,
            guestId: 1,
            amount: 10,
            isReceived: true,
            eventType: '婚礼',
            date: thisMonth,
          ),
          Gift(
            id: 3,
            guestId: 1,
            amount: 999,
            isReceived: true,
            eventType: '婚礼',
            date: lastMonthLastMoment,
          ),
        ],
        guests: [],
        selectedYear: null,
      );

      expect(snapshot.insights.first.value, '下降 99.5%');
    });

    test('不存在的 selectedYear 回退为 null', () {
      final gifts = [
        Gift(
            id: 1,
            guestId: 1,
            amount: 100,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2023, 6, 1)),
      ];
      final snapshot = service.buildSnapshot(
        gifts: gifts,
        guests: [],
        selectedYear: 2099,
      );

      expect(snapshot.selectedYear, isNull);
      expect(snapshot.yearFilteredGifts, hasLength(1));
    });
  });

  group('StatisticsInsight.icon', () {
    test('icon 字段返回正确 IconData', () {
      const insight = StatisticsInsight(
        title: '测试',
        value: '100',
        description: '描述',
        icon: Icons.auto_awesome,
      );

      expect(insight.icon, isA<IconData>());
      expect(insight.icon, Icons.auto_awesome);
    });

    test('icon 字段保留 MaterialIcons 字体族', () {
      const insight = StatisticsInsight(
        title: '测试',
        value: '100',
        description: '描述',
        icon: Icons.auto_awesome,
      );

      expect(insight.icon.fontFamily, 'MaterialIcons');
    });
  });

  group('StatisticsOverviewAccumulator', () {
    Map<String, dynamic> row({
      required int id,
      required int guestId,
      required double amount,
      required bool isReceived,
      required String eventType,
      required DateTime date,
    }) =>
        {
          'id': id,
          'guestId': guestId,
          'amount': amount,
          'isReceived': isReceived,
          'eventType': eventType,
          'date': date.toIso8601String(),
        };

    test('逐行聚合并只返回选中年度分类的最近详情', () {
      final guests = [
        Guest(id: 1, name: '张三', relationship: '朋友'),
        Guest(id: 2, name: '李四', relationship: '同事'),
      ];
      final accumulator = service.createOverviewAccumulator(
        guests: guests,
        selectedYear: 2024,
        selectedCategory: '婚礼',
        recentLimit: 1,
      );

      accumulator.addRow(row(
        id: 1,
        guestId: 1,
        amount: 100,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(2024, 3, 1),
      ));
      accumulator.addRow(row(
        id: 2,
        guestId: 1,
        amount: 200,
        isReceived: false,
        eventType: '婚礼',
        date: DateTime(2024, 5, 1),
      ));
      accumulator.addRow(row(
        id: 3,
        guestId: 2,
        amount: 300,
        isReceived: true,
        eventType: '生日',
        date: DateTime(2023, 12, 1),
      ));
      accumulator.addRow(row(
        id: 4,
        guestId: 1,
        amount: 100,
        isReceived: true,
        eventType: '乔迁',
        date: DateTime(2024, 8, 1),
      ));

      final overview = accumulator.build();
      expect(overview.availableYears, [2024, 2023]);
      expect(overview.selectedYear, 2024);
      expect(overview.allTimeRecordCount, 4);
      expect(
        overview.categories.map((category) => category.category),
        ['婚礼', '乔迁'],
      );
      expect(overview.categoryRecordCount, 2);
      expect(overview.categoryTotalAmount, 300);
      expect(overview.recentCategoryGifts, hasLength(1));
      expect(overview.recentCategoryGifts.single.id, 2);
      expect(overview.guestMap.keys, {1});
      expect(
        overview.insights.map((insight) => insight.title),
        containsAll(['最常见礼金金额', '最常往来联系人']),
      );
      expect(
        overview.insights
            .singleWhere((insight) => insight.title == '最常往来联系人')
            .value,
        '张三',
      );
    });

    test('无效年份回退全部记录并按日期与 id 倒序保留最近窗口', () {
      final accumulator = service.createOverviewAccumulator(
        guests: [],
        selectedYear: 2099,
        selectedCategory: '婚礼',
        recentLimit: 2,
      );
      accumulator.addRow(row(
        id: 8,
        guestId: 1,
        amount: 10,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(2023, 1, 1),
      ));
      accumulator.addRow(row(
        id: 2,
        guestId: 1,
        amount: 20,
        isReceived: false,
        eventType: '婚礼',
        date: DateTime(2024, 1, 1),
      ));
      accumulator.addRow(row(
        id: 3,
        guestId: 1,
        amount: 30,
        isReceived: true,
        eventType: '婚礼',
        date: DateTime(2024, 1, 1),
      ));

      final overview = accumulator.build();
      expect(overview.selectedYear, isNull);
      expect(overview.availableYears, [2024, 2023]);
      expect(overview.categoryRecordCount, 3);
      expect(overview.categoryTotalAmount, 60);
      expect(overview.recentCategoryGifts.map((gift) => gift.id), [3, 2]);
    });

    test('空扫描返回默认洞察且不会生成详情', () {
      final overview = service.createOverviewAccumulator(
        guests: [],
        selectedYear: null,
        selectedCategory: '婚礼',
      ).build();

      expect(overview.allTimeRecordCount, 0);
      expect(overview.categories, isEmpty);
      expect(overview.recentCategoryGifts, isEmpty);
      expect(overview.insights.single.title, '开始记录');
    });
  });
}
