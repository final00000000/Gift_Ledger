import 'package:flutter/material.dart';

import '../gift.dart';
import '../guest.dart';

class StatisticsInsight {
  const StatisticsInsight({
    required this.title,
    required this.value,
    required this.description,
    required this.icon,
  });

  final String title;
  final String value;
  final String description;
  final IconData icon;
}

class StatisticsCategorySummary {
  const StatisticsCategorySummary({
    required this.category,
    required this.received,
    required this.sent,
    required this.recordCount,
  });

  final String category;
  final double received;
  final double sent;
  final int recordCount;
}

/// 聚合图表数据与一个分类的有限详情窗口。
class StatisticsOverview {
  factory StatisticsOverview({
    required List<int> availableYears,
    required int? selectedYear,
    required int allTimeRecordCount,
    required List<StatisticsCategorySummary> categories,
    required List<StatisticsInsight> insights,
    required int categoryRecordCount,
    required double categoryTotalAmount,
    required List<Gift> recentCategoryGifts,
    required Map<int, Guest> guestMap,
  }) =>
      StatisticsOverview._(
        availableYears: List.unmodifiable(availableYears),
        selectedYear: selectedYear,
        allTimeRecordCount: allTimeRecordCount,
        categories: List.unmodifiable(categories),
        insights: List.unmodifiable(insights),
        categoryRecordCount: categoryRecordCount,
        categoryTotalAmount: categoryTotalAmount,
        recentCategoryGifts: List.unmodifiable(recentCategoryGifts),
        guestMap: Map.unmodifiable(guestMap),
      );

  const StatisticsOverview._({
    required this.availableYears,
    required this.selectedYear,
    required this.allTimeRecordCount,
    required this.categories,
    required this.insights,
    required this.categoryRecordCount,
    required this.categoryTotalAmount,
    required this.recentCategoryGifts,
    required this.guestMap,
  });

  final List<int> availableYears;
  final int? selectedYear;
  final int allTimeRecordCount;
  final List<StatisticsCategorySummary> categories;
  final List<StatisticsInsight> insights;
  final int categoryRecordCount;
  final double categoryTotalAmount;
  final List<Gift> recentCategoryGifts;
  final Map<int, Guest> guestMap;
}
