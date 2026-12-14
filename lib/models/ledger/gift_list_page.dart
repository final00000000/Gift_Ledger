import '../gift.dart';
import '../guest.dart';

/// 记录页的数据库筛选条件与分页位置。
class GiftListQuery {
  const GiftListQuery({
    this.isReceived,
    this.category,
    this.searchQuery = '',
    this.offset = 0,
    this.limit = 80,
    this.includeSummary = true,
  });

  final bool? isReceived;
  final String? category;
  final String searchQuery;
  final int offset;
  final int limit;
  final bool includeSummary;
}

/// 单页记录及筛选结果汇总；summary=false 时可用于后续滚动加载。
class GiftListPage {
  const GiftListPage({
    required this.query,
    required this.gifts,
    required this.guests,
    this.totalCount = 0,
    this.totalAmount = 0,
  });

  final GiftListQuery query;
  final List<Gift> gifts;
  final Map<int, Guest> guests;
  final int totalCount;
  final double totalAmount;
}
