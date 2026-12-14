import 'package:flutter/material.dart' show Icons;
import 'package:sqflite/sqflite.dart';

import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../models/ledger/statistics_overview.dart';

/// 将统计读取与写入服务分开，聚合结果直接从 SQL 返回。
class NativeStatisticsQueries {
  const NativeStatisticsQueries(this._database);

  final Database _database;

  Future<StatisticsOverview> loadOverview({
    required int? selectedYear,
    required String? selectedCategory,
    required int recentLimit,
  }) =>
      _database.transaction((db) async {
        final yearRows = await db.rawQuery(
          'SELECT DISTINCT CAST(substr(date, 1, 4) AS INTEGER) AS year '
          'FROM gifts ORDER BY year DESC',
        );
        final years = yearRows.map((row) => row['year'] as int).toList();
        final year = selectedYear != null && years.contains(selectedYear)
            ? selectedYear
            : null;
        final yearWhere = year == null ? '' : 'WHERE date >= ? AND date < ?';
        final yearArgs = year == null
            ? <Object?>[]
            : <Object?>[
                DateTime(year, 1, 1).toIso8601String(),
                DateTime(year + 1, 1, 1).toIso8601String(),
              ];
        final categoryRows = await db.rawQuery('''
          SELECT eventType AS category,
            SUM(CASE WHEN isReceived = 1 THEN amount ELSE 0 END) AS received,
            SUM(CASE WHEN isReceived = 0 THEN amount ELSE 0 END) AS sent,
            COUNT(*) AS recordCount
          FROM gifts $yearWhere
          GROUP BY eventType
          ORDER BY MAX(date) DESC, MAX(id) DESC
        ''', yearArgs);

        // 分类汇总已经包含完整金额和总数，避免对同一分类再次扫描。
        final category = selectedCategory == null
            ? null
            : categoryRows.where((row) => row['category'] == selectedCategory);
        final selected = category?.firstOrNull;
        final categoryCount = (selected?['recordCount'] as num?)?.toInt() ?? 0;
        final categoryAmount =
            ((selected?['received'] as num?)?.toDouble() ?? 0) +
                ((selected?['sent'] as num?)?.toDouble() ?? 0);

        var recent = <Gift>[];
        var guestMap = <int, Guest>{};
        if (selectedCategory != null && selected != null) {
          final filters = <String>['eventType = ?'];
          final args = <Object?>[selectedCategory];
          if (year != null) {
            filters.add('date >= ? AND date < ?');
            args.addAll(yearArgs);
          }
          final rows = await db.rawQuery('''
            SELECT * FROM gifts WHERE ${filters.join(' AND ')}
            ORDER BY date DESC, id DESC LIMIT ?
          ''', [...args, recentLimit.clamp(0, 100)]);
          recent = rows.map(Gift.fromMap).toList(growable: false);
          final guestIds = recent.map((gift) => gift.guestId).toSet().toList();
          if (guestIds.isNotEmpty) {
            final rows = await db.query(
              'guests',
              where: 'id IN (${List.filled(guestIds.length, '?').join(',')})',
              whereArgs: guestIds,
            );
            guestMap = {
              for (final row in rows) row['id'] as int: Guest.fromMap(row),
            };
          }
        }

        final countRows =
            await db.rawQuery('SELECT COUNT(*) AS total FROM gifts');
        return StatisticsOverview(
          availableYears: years,
          selectedYear: year,
          allTimeRecordCount: (countRows.first['total'] as num).toInt(),
          categories: [
            for (final row in categoryRows)
              StatisticsCategorySummary(
                category: row['category'] as String,
                received: (row['received'] as num?)?.toDouble() ?? 0,
                sent: (row['sent'] as num?)?.toDouble() ?? 0,
                recordCount: (row['recordCount'] as num).toInt(),
              ),
          ],
          insights: await _loadInsights(db),
          categoryRecordCount: categoryCount,
          categoryTotalAmount: categoryAmount,
          recentCategoryGifts: recent,
          guestMap: guestMap,
        );
      });

  Future<List<StatisticsInsight>> _loadInsights(DatabaseExecutor db) async {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, 1).toIso8601String();
    final nextMonth = DateTime(now.year, now.month + 1, 1).toIso8601String();
    final lastMonth = DateTime(now.year, now.month - 1, 1).toIso8601String();
    final thisMonthRows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total FROM gifts
      WHERE isReceived = 1 AND date >= ? AND date < ?
    ''', [thisMonth, nextMonth]);
    final lastMonthRows = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) AS total FROM gifts
      WHERE isReceived = 1 AND date >= ? AND date < ?
    ''', [lastMonth, thisMonth]);
    final thisReceived = (thisMonthRows.first['total'] as num).toDouble();
    final lastReceived = (lastMonthRows.first['total'] as num).toDouble();
    double? trend;
    if (lastReceived > 0) {
      trend = ((thisReceived - lastReceived) / lastReceived) * 100;
    } else if (thisReceived > 0) {
      trend = 100;
    }

    final insights = <StatisticsInsight>[];
    if (trend != null) {
      final up = trend >= 0;
      insights.add(StatisticsInsight(
        title: '本月收礼趋势',
        value: '${up ? '增长' : '下降'} ${trend.abs().toStringAsFixed(1)}%',
        description: '相比上月',
        icon: up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
      ));
    }

    final commonAmount = await db.rawQuery('''
      SELECT amount, COUNT(*) AS frequency FROM gifts
      GROUP BY amount ORDER BY frequency DESC, MAX(date) DESC, MAX(id) DESC
      LIMIT 1
    ''');
    if (commonAmount.isNotEmpty) {
      final amount = (commonAmount.first['amount'] as num).toDouble();
      insights.add(StatisticsInsight(
        title: '最常见礼金金额',
        value: '¥${amount.toStringAsFixed(0)}',
        description: '出现频率最高',
        icon: Icons.attach_money_rounded,
      ));
    }

    final frequentContact = await db.rawQuery('''
      SELECT frequency.guestId, guests.name, frequency.recordCount
      FROM (
        SELECT guestId, COUNT(*) AS recordCount, MAX(date) AS latestDate,
          MAX(id) AS latestId
        FROM gifts GROUP BY guestId
      ) AS frequency
      INNER JOIN guests ON guests.id = frequency.guestId
      ORDER BY frequency.recordCount DESC, frequency.latestDate DESC,
        frequency.latestId DESC
      LIMIT 1
    ''');
    if (frequentContact.isNotEmpty) {
      insights.add(StatisticsInsight(
        title: '最常往来联系人',
        value: frequentContact.first['name'] as String,
        description:
            '共 ${(frequentContact.first['recordCount'] as num).toInt()} 次往来',
        icon: Icons.person_rounded,
      ));
    }

    if (insights.isEmpty) {
      return const [
        StatisticsInsight(
          title: '开始记录',
          value: '添加更多记录解锁洞察',
          description: '智能分析您的礼金往来',
          icon: Icons.auto_awesome,
        ),
      ];
    }
    return insights;
  }
}
