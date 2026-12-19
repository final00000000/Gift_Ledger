import 'package:flutter/foundation.dart';

import 'event_book.dart';
import 'gift.dart';

/// 同一轮 Excel 筛选数据，避免展示筛选项与生成文件时重复读取礼金。
@immutable
class ExcelExportSnapshot {
  ExcelExportSnapshot({
    required this.gifts,
    required List<EventBook> books,
  }) : options = ExcelExportOptions.fromLedger(gifts: gifts, books: books);

  /// 由导出服务独占持有，筛选弹窗显示期间不会修改这份礼金结果。
  final List<Gift> gifts;
  final ExcelExportOptions options;
}

/// Excel 明细表的可选筛选条件；空字段代表不限制该维度。
@immutable
class ExcelExportFilter {
  const ExcelExportFilter({this.year, this.eventBookId});

  final int? year;
  final int? eventBookId;

  bool matches(Gift gift) =>
      (year == null || gift.date.year == year) &&
      (eventBookId == null || gift.eventBookId == eventBookId);
}

/// 筛选器可选项，排序与账本模型分离，避免修改存储返回的集合。
@immutable
class ExcelExportOptions {
  ExcelExportOptions({required List<int> years, required List<EventBook> books})
      : years = List.unmodifiable(years),
        books = List.unmodifiable(books);

  final List<int> years;
  final List<EventBook> books;

  factory ExcelExportOptions.fromLedger({
    required Iterable<Gift> gifts,
    required Iterable<EventBook> books,
  }) {
    final years = gifts.map((gift) => gift.date.year).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    final sortedBooks = books.toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.name.compareTo(b.name);
      });
    return ExcelExportOptions(years: years, books: sortedBooks);
  }
}

/// 筛选范围没有数据时阻止生成或保存空工作簿。
class EmptyExcelExportException implements Exception {
  const EmptyExcelExportException();

  @override
  String toString() => '所选范围没有可导出的记录';
}
