part of '../database_service_web_indexed.dart';

mixin WebLedgerStatistics {
  Future<List<Gift>> getAllGifts();
  Future<List<Gift>> getGiftsByEventBook(int eventBookId);
  Future<Gift?> getGiftById(int id);
  Future<int> updateGift(Gift gift);
  Future<void> linkGiftRecordsAtomic(int first, int second);
  Future<void> _ensureInitialized();
  // 统计方法
  Future<double> getEventBookReceivedTotal(int eventBookId) async {
    final gifts = await getGiftsByEventBook(eventBookId);
    return gifts
        .where((g) => g.isReceived)
        .fold<double>(0.0, (sum, g) => sum + g.amount);
  }

  Future<double> getEventBookSentTotal(int eventBookId) async {
    final gifts = await getGiftsByEventBook(eventBookId);
    return gifts
        .where((g) => !g.isReceived)
        .fold<double>(0.0, (sum, g) => sum + g.amount);
  }

  Future<int> getEventBookGiftCount(int eventBookId) async {
    final gifts = await getGiftsByEventBook(eventBookId);
    return gifts.length;
  }

  Future<Map<int, int>> getEventBookGiftCounts(List<int> eventBookIds) async {
    await _ensureInitialized();
    if (eventBookIds.isEmpty) {
      return const <int, int>{};
    }

    final counts = <int, int>{};
    for (final id in eventBookIds.toSet()) {
      counts[id] = (await getGiftsByEventBook(id)).length;
    }

    return counts;
  }

  Future<double> getTotalReceived({bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    final filtered = includeEventBooks
        ? gifts.where((g) => g.isReceived)
        : gifts.where((g) => g.isReceived && g.eventBookId == null);
    return filtered.fold<double>(0.0, (sum, g) => sum + g.amount);
  }

  Future<double> getTotalSent({bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    final filtered = includeEventBooks
        ? gifts.where((g) => !g.isReceived)
        : gifts.where((g) => !g.isReceived && g.eventBookId == null);
    return filtered.fold<double>(0.0, (sum, g) => sum + g.amount);
  }

  Future<Map<int, double>> getGuestReceivedTotals(
      {bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    final filtered = includeEventBooks
        ? gifts.where((g) => g.isReceived)
        : gifts.where((g) => g.isReceived && g.eventBookId == null);

    final Map<int, double> totals = {};
    for (final gift in filtered) {
      totals[gift.guestId] = (totals[gift.guestId] ?? 0) + gift.amount;
    }
    return totals;
  }

  Future<Map<int, double>> getGuestSentTotals(
      {bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    final filtered = includeEventBooks
        ? gifts.where((g) => !g.isReceived)
        : gifts.where((g) => !g.isReceived && g.eventBookId == null);

    final Map<int, double> totals = {};
    for (final gift in filtered) {
      totals[gift.guestId] = (totals[gift.guestId] ?? 0) + gift.amount;
    }
    return totals;
  }

  // 还礼追踪方法
  Future<List<Gift>> getUnreturnedGifts({bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    return gifts.where((g) {
      final matchesFilter = includeEventBooks || g.eventBookId == null;
      return g.isReceived && !g.isReturned && matchesFilter;
    }).toList();
  }

  Future<List<Gift>> getPendingReceipts({bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    return gifts.where((g) {
      final matchesFilter = includeEventBooks || g.eventBookId == null;
      return !g.isReceived && !g.isReturned && matchesFilter;
    }).toList();
  }

  Future<int> updateReturnStatus(int giftId,
      {required bool isReturned, int? relatedRecordId}) async {
    final target = await getGiftById(giftId);
    if (target == null) throw StateError('礼金记录不存在');

    final updated = target.copyWith(
      isReturned: isReturned,
      relatedRecordId: relatedRecordId,
    );

    return await updateGift(updated);
  }

  Future<int> incrementRemindedCount(int giftId) async {
    final target = await getGiftById(giftId);
    if (target == null) throw StateError('礼金记录不存在');

    final updated = target.copyWith(
      remindedCount: target.remindedCount + 1,
    );

    return await updateGift(updated);
  }

  Future<void> linkGiftRecords(int first, int second) =>
      linkGiftRecordsAtomic(first, second);

  Future<int> getPendingCount({bool includeEventBooks = true}) async {
    final gifts = await getAllGifts();
    return gifts.where((g) {
      final matchesFilter = includeEventBooks || g.eventBookId == null;
      return !g.isReturned && matchesFilter;
    }).length;
  }

  // SQL 聚合查询方法（Web 平台使用应用层计算）
  Future<Map<String, double>> getMonthlyStats(int year, int month) async {
    final gifts = await getAllGifts();
    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month + 1, 1);

    double received = 0.0;
    double sent = 0.0;

    for (final gift in gifts) {
      if (gift.date.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
          gift.date.isBefore(endDate)) {
        if (gift.isReceived) {
          received += gift.amount;
        } else {
          sent += gift.amount;
        }
      }
    }

    return {'received': received, 'sent': sent};
  }

  Future<double?> getMostCommonAmount() async {
    final gifts = await getAllGifts();
    if (gifts.isEmpty) return null;

    final amountCount = <double, int>{};
    for (final gift in gifts) {
      amountCount[gift.amount] = (amountCount[gift.amount] ?? 0) + 1;
    }

    var maxCount = 0;
    double? mostCommon;
    amountCount.forEach((amount, count) {
      if (count > maxCount) {
        maxCount = count;
        mostCommon = amount;
      }
    });

    return mostCommon;
  }

  Future<Map<String, dynamic>?> getMostFrequentContact() async {
    final gifts = await getAllGifts();
    if (gifts.isEmpty) return null;

    final contactCount = <int, int>{};
    for (final gift in gifts) {
      contactCount[gift.guestId] = (contactCount[gift.guestId] ?? 0) + 1;
    }

    var maxCount = 0;
    int? mostFrequentId;
    contactCount.forEach((guestId, count) {
      if (count > maxCount) {
        maxCount = count;
        mostFrequentId = guestId;
      }
    });

    if (mostFrequentId == null) return null;

    return {
      'guestId': mostFrequentId,
      'count': maxCount,
    };
  }

  Future<Map<String, double>> getYearlyStats(int year) async {
    final gifts = await getAllGifts();
    final startDate = DateTime(year, 1, 1);
    final endDate = DateTime(year + 1, 1, 1);

    double received = 0.0;
    double sent = 0.0;
    int count = 0;

    for (final gift in gifts) {
      if (gift.date.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
          gift.date.isBefore(endDate)) {
        count++;
        if (gift.isReceived) {
          received += gift.amount;
        } else {
          sent += gift.amount;
        }
      }
    }

    return {
      'received': received,
      'sent': sent,
      'count': count.toDouble(),
    };
  }
}
