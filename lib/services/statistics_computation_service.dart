import 'package:flutter/material.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/statistics_overview.dart';

export '../models/ledger/statistics_overview.dart'
    show StatisticsInsight, StatisticsOverview;

class StatisticsSnapshot {
  const StatisticsSnapshot({
    required this.allGifts,
    required this.guestMap,
    required this.availableYears,
    required this.selectedYear,
    required this.yearFilteredGifts,
    required this.insights,
  });

  final List<Gift> allGifts;
  final Map<int, Guest> guestMap;
  final List<int> availableYears;
  final int? selectedYear;
  final List<Gift> yearFilteredGifts;
  final List<StatisticsInsight> insights;
}

class StatisticsComputationService {
  const StatisticsComputationService();

  /// 为 IndexedDB 等逐行读取场景创建有界统计累积器。
  ///
  /// 扫描期间只保留聚合值，以及最近记录的有限窗口；完整礼金模型只在
  /// [StatisticsOverviewAccumulator.build] 中为最终详情窗口创建。
  StatisticsOverviewAccumulator createOverviewAccumulator({
    required List<Guest> guests,
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) =>
      StatisticsOverviewAccumulator._(
        service: this,
        guests: guests,
        selectedYear: selectedYear,
        selectedCategory: selectedCategory,
        recentLimit: recentLimit,
      );

  StatisticsSnapshot buildSnapshot({
    required List<Gift> gifts,
    required List<Guest> guests,
    required int? selectedYear,
  }) {
    final guestMap = {for (final guest in guests) guest.id!: guest};
    final years = <int>{};
    final selectedYearGifts = selectedYear == null ? null : <Gift>[];
    final amountCount = <double, int>{};
    final contactCount = <int, int>{};
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1);
    final lastMonth = DateTime(now.year, now.month - 1, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    var thisMonthReceived = 0.0;
    var lastMonthReceived = 0.0;

    // 年份、选中年度和洞察共用一次扫描，避免同一快照重复遍历全量记录。
    for (final gift in gifts) {
      final year = gift.date.year;
      years.add(year);
      if (selectedYear != null && year == selectedYear) {
        selectedYearGifts!.add(gift);
      }

      if (gift.isReceived) {
        if (!gift.date.isBefore(thisMonth) && gift.date.isBefore(nextMonth)) {
          thisMonthReceived += gift.amount;
        } else if (!gift.date.isBefore(lastMonth) &&
            gift.date.isBefore(thisMonth)) {
          lastMonthReceived += gift.amount;
        }
      }
      amountCount[gift.amount] = (amountCount[gift.amount] ?? 0) + 1;
      contactCount[gift.guestId] = (contactCount[gift.guestId] ?? 0) + 1;
    }

    final availableYears = years.toList()..sort((a, b) => b.compareTo(a));
    final resolvedYear = selectedYear != null && years.contains(selectedYear)
        ? selectedYear
        : null;
    final yearFilteredGifts = resolvedYear == null ? gifts : selectedYearGifts!;

    return StatisticsSnapshot(
      allGifts: gifts,
      guestMap: guestMap,
      availableYears: availableYears,
      selectedYear: resolvedYear,
      yearFilteredGifts: yearFilteredGifts,
      insights: _buildInsights(
        hasGifts: gifts.isNotEmpty,
        guestMap: guestMap,
        thisMonthReceived: thisMonthReceived,
        lastMonthReceived: lastMonthReceived,
        amountCount: amountCount,
        contactCount: contactCount,
      ),
    );
  }

  StatisticsOverview buildOverview({
    required List<Gift> gifts,
    required List<Guest> guests,
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) {
    final snapshot = buildSnapshot(
      gifts: gifts,
      guests: guests,
      selectedYear: selectedYear,
    );
    final categories = <String, _CategoryAccumulator>{};
    final visible = snapshot.yearFilteredGifts;
    var categoryCount = 0;
    var categoryAmount = 0.0;
    final matching = <Gift>[];
    final targetCategory = selectedCategory;
    for (final gift in visible) {
      final aggregate = categories.putIfAbsent(
        gift.eventType,
        _CategoryAccumulator.new,
      );
      aggregate.count++;
      if (gift.isReceived) {
        aggregate.received += gift.amount;
      } else {
        aggregate.sent += gift.amount;
      }
      if (targetCategory == gift.eventType) {
        categoryCount++;
        categoryAmount += gift.amount;
        matching.add(gift);
      }
    }
    matching.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
    final recent = matching.take(recentLimit.clamp(0, 100)).toList();
    final recentGuestIds = recent.map((gift) => gift.guestId).toSet();
    return StatisticsOverview(
      availableYears: snapshot.availableYears,
      selectedYear: snapshot.selectedYear,
      allTimeRecordCount: gifts.length,
      categories: [
        for (final entry in categories.entries)
          StatisticsCategorySummary(
            category: entry.key,
            received: entry.value.received,
            sent: entry.value.sent,
            recordCount: entry.value.count,
          ),
      ],
      insights: snapshot.insights,
      categoryRecordCount: categoryCount,
      categoryTotalAmount: categoryAmount,
      recentCategoryGifts: recent,
      guestMap: {
        for (final id in recentGuestIds)
          if (snapshot.guestMap[id] case final guest?) id: guest,
      },
    );
  }

  List<StatisticsInsight> _buildInsights({
    required bool hasGifts,
    required Map<int, Guest> guestMap,
    required double thisMonthReceived,
    required double lastMonthReceived,
    required Map<double, int> amountCount,
    required Map<int, int> contactCount,
  }) {
    if (!hasGifts) {
      return const [
        StatisticsInsight(
          title: '开始记录',
          value: '添加更多记录解锁洞察',
          description: '智能分析您的礼金往来',
          icon: Icons.auto_awesome,
        ),
      ];
    }

    double? receivedTrend;
    if (lastMonthReceived > 0) {
      receivedTrend =
          ((thisMonthReceived - lastMonthReceived) / lastMonthReceived) * 100;
    } else if (thisMonthReceived > 0) {
      receivedTrend = 100;
    }

    double? mostCommonAmount;
    if (amountCount.isNotEmpty) {
      var maxCount = 0;
      amountCount.forEach((amount, count) {
        if (count > maxCount) {
          maxCount = count;
          mostCommonAmount = amount;
        }
      });
    }

    String? mostFrequentContact;
    var mostFrequentContactCount = 0;
    if (contactCount.isNotEmpty) {
      int? mostFrequentId;
      contactCount.forEach((guestId, count) {
        if (count > mostFrequentContactCount) {
          mostFrequentContactCount = count;
          mostFrequentId = guestId;
        }
      });
      if (mostFrequentId != null && guestMap.containsKey(mostFrequentId)) {
        mostFrequentContact = guestMap[mostFrequentId]!.name;
      }
    }

    final insights = <StatisticsInsight>[];
    if (receivedTrend != null) {
      final isUp = receivedTrend >= 0;
      insights.add(
        StatisticsInsight(
          title: '本月收礼趋势',
          value:
              '${isUp ? '增长' : '下降'} ${receivedTrend.abs().toStringAsFixed(1)}%',
          description: '相比上月',
          icon: isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
        ),
      );
    }

    if (mostCommonAmount != null) {
      insights.add(
        StatisticsInsight(
          title: '最常见礼金金额',
          value: '¥${mostCommonAmount!.toStringAsFixed(0)}',
          description: '出现频率最高',
          icon: Icons.attach_money_rounded,
        ),
      );
    }

    if (mostFrequentContact != null) {
      insights.add(
        StatisticsInsight(
          title: '最常往来联系人',
          value: mostFrequentContact,
          description: '共 $mostFrequentContactCount 次往来',
          icon: Icons.person_rounded,
        ),
      );
    }

    if (insights.isEmpty) {
      insights.add(
        const StatisticsInsight(
          title: '开始记录',
          value: '添加更多记录解锁洞察',
          description: '智能分析您的礼金往来',
          icon: Icons.auto_awesome,
        ),
      );
    }

    return insights;
  }
}

class _CategoryAccumulator {
  int count = 0;
  double received = 0;
  double sent = 0;
}

/// 逐行消费存储 Map 并构建统计结果，避免 Web 端先创建全量 Gift 对象。
class StatisticsOverviewAccumulator {
  StatisticsOverviewAccumulator._({
    required StatisticsComputationService service,
    required List<Guest> guests,
    required int? selectedYear,
    required String? selectedCategory,
    required int recentLimit,
  })  : _service = service,
        _guestsById = {for (final guest in guests) guest.id!: guest},
        _selectedYear = selectedYear,
        _selectedCategory = selectedCategory,
        _recentLimit = recentLimit < 0
            ? 0
            : recentLimit > 100
                ? 100
                : recentLimit;

  final StatisticsComputationService _service;
  final Map<int, Guest> _guestsById;
  final int? _selectedYear;
  final String? _selectedCategory;
  final int _recentLimit;
  final Set<int> _years = {};
  final Map<String, _StatisticsCategoryTotals> _allCategories = {};
  final Map<String, _StatisticsCategoryTotals> _selectedYearCategories = {};
  final List<_RecentStatisticsGift> _allRecentCategoryRows = [];
  final List<_RecentStatisticsGift> _selectedYearRecentCategoryRows = [];
  final Map<double, int> _amountCount = {};
  final Map<int, int> _contactCount = {};
  final DateTime _thisMonth = _monthStart(DateTime.now());
  late final DateTime _lastMonth =
      DateTime(_thisMonth.year, _thisMonth.month - 1);
  late final DateTime _nextMonth =
      DateTime(_thisMonth.year, _thisMonth.month + 1);
  int _recordCount = 0;
  double _thisMonthReceived = 0;
  double _lastMonthReceived = 0;

  /// 接收单条 Gift.toMap() 格式的记录。
  void addRow(Map<String, dynamic> row) {
    final date = DateTime.parse(row['date'] as String);
    final year = date.year;
    final guestId = (row['guestId'] as num).toInt();
    final amount = (row['amount'] as num).toDouble();
    final isReceived = row['isReceived'] == true || row['isReceived'] == 1;
    final eventType = row['eventType'] as String;
    _recordCount++;
    _years.add(year);

    if (isReceived) {
      if (!date.isBefore(_thisMonth) && date.isBefore(_nextMonth)) {
        _thisMonthReceived += amount;
      } else if (!date.isBefore(_lastMonth) && date.isBefore(_thisMonth)) {
        _lastMonthReceived += amount;
      }
    }
    _amountCount[amount] = (_amountCount[amount] ?? 0) + 1;
    _contactCount[guestId] = (_contactCount[guestId] ?? 0) + 1;

    _addCategory(_allCategories, eventType, amount, isReceived);
    if (_selectedYear == year) {
      _addCategory(_selectedYearCategories, eventType, amount, isReceived);
    }

    if (_selectedCategory != eventType || _recentLimit == 0) return;
    final id = (row['id'] as num?)?.toInt() ?? 0;
    _insertRecent(_allRecentCategoryRows, row, date, id);
    if (_selectedYear == year) {
      _insertRecent(_selectedYearRecentCategoryRows, row, date, id);
    }
  }

  /// Adds only guests required by the final overview.
  void addGuests(Iterable<Guest> guests) {
    for (final guest in guests) {
      final id = guest.id;
      if (id != null) _guestsById[id] = guest;
    }
  }

  /// IDs needed for the frequent-contact insight and visible recent details.
  Set<int> get requiredGuestIds {
    final resolvedYear = _selectedYear != null && _years.contains(_selectedYear)
        ? _selectedYear
        : null;
    final recentRows = resolvedYear == null
        ? _allRecentCategoryRows
        : _selectedYearRecentCategoryRows;
    final ids = {
      for (final item in recentRows) (item.row['guestId'] as num).toInt()
    };
    int? frequentGuestId;
    var frequentCount = 0;
    _contactCount.forEach((guestId, count) {
      if (count > frequentCount) {
        frequentCount = count;
        frequentGuestId = guestId;
      }
    });
    if (frequentGuestId != null) ids.add(frequentGuestId!);
    return Set.unmodifiable(ids);
  }

  /// 返回不可变统计结果；仅将有限的最近记录转换为 Gift。
  StatisticsOverview build() {
    final availableYears = _years.toList()..sort((a, b) => b.compareTo(a));
    final resolvedYear = _selectedYear != null && _years.contains(_selectedYear)
        ? _selectedYear
        : null;
    final categories =
        resolvedYear == null ? _allCategories : _selectedYearCategories;
    final category =
        _selectedCategory == null ? null : categories[_selectedCategory];
    final recentRows = resolvedYear == null
        ? _allRecentCategoryRows
        : _selectedYearRecentCategoryRows;
    final recentGifts = [
      for (final item in recentRows) Gift.fromMap(item.row),
    ];
    final recentGuestIds = {for (final gift in recentGifts) gift.guestId};

    return StatisticsOverview(
      availableYears: availableYears,
      selectedYear: resolvedYear,
      allTimeRecordCount: _recordCount,
      categories: [
        for (final entry in categories.entries)
          StatisticsCategorySummary(
            category: entry.key,
            received: entry.value.received,
            sent: entry.value.sent,
            recordCount: entry.value.count,
          ),
      ],
      insights: _service._buildInsights(
        hasGifts: _recordCount > 0,
        guestMap: _guestsById,
        thisMonthReceived: _thisMonthReceived,
        lastMonthReceived: _lastMonthReceived,
        amountCount: _amountCount,
        contactCount: _contactCount,
      ),
      categoryRecordCount: category?.count ?? 0,
      categoryTotalAmount: category?.totalAmount ?? 0,
      recentCategoryGifts: recentGifts,
      guestMap: {
        for (final id in recentGuestIds)
          if (_guestsById[id] case final guest?) id: guest,
      },
    );
  }

  void _addCategory(
    Map<String, _StatisticsCategoryTotals> target,
    String eventType,
    double amount,
    bool isReceived,
  ) {
    final totals = target.putIfAbsent(
      eventType,
      _StatisticsCategoryTotals.new,
    );
    totals.count++;
    totals.totalAmount += amount;
    if (isReceived) {
      totals.received += amount;
    } else {
      totals.sent += amount;
    }
  }

  void _insertRecent(
    List<_RecentStatisticsGift> recentRows,
    Map<String, dynamic> row,
    DateTime date,
    int id,
  ) {
    var index = 0;
    while (index < recentRows.length) {
      final existing = recentRows[index];
      final byDate = date.compareTo(existing.date);
      if (byDate > 0 || (byDate == 0 && id > existing.id)) break;
      index++;
    }
    if (index == recentRows.length && recentRows.length == _recentLimit) return;
    recentRows.insert(
      index,
      _RecentStatisticsGift(
        row: Map<String, dynamic>.from(row),
        date: date,
        id: id,
      ),
    );
    if (recentRows.length > _recentLimit) recentRows.removeLast();
  }

  static DateTime _monthStart(DateTime date) => DateTime(date.year, date.month);
}

class _StatisticsCategoryTotals {
  int count = 0;
  double received = 0;
  double sent = 0;
  double totalAmount = 0;
}

class _RecentStatisticsGift {
  const _RecentStatisticsGift({
    required this.row,
    required this.date,
    required this.id,
  });

  final Map<String, dynamic> row;
  final DateTime date;
  final int id;
}
