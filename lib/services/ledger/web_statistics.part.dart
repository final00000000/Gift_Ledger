part of '../database_service_web_indexed.dart';

mixin WebLedgerStatistics {
  static const _statisticsCacheLimit = 8;
  final Map<_StatisticsOverviewKey, StatisticsOverview> _statisticsCache = {};
  final Map<_StatisticsOverviewKey, Future<StatisticsOverview>>
      _statisticsPending = {};

  WebIndexedLedgerStorage? get _indexed;
  List<Guest>? get _cachedGuests;
  DateTime Function()? get _statisticsClockForTesting;
  Future<void> _ensureSmallCachesCurrent();
  Future<void> _ensureInitialized();
  Future<Guest?> getGuestById(int id);

  Future<List<Gift>> getAllGifts() async {
    await _ensureInitialized();
    final gifts = (await _indexed!.readAll('gifts')).map(Gift.fromMap).toList()
      ..sort((a, b) {
        final dateOrder = b.date.compareTo(a.date);
        return dateOrder != 0 ? dateOrder : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    return gifts;
  }

  Future<GiftListPage> getGiftPage(GiftListQuery query) async {
    await _ensureSmallCachesCurrent();
    final guestById = {for (final guest in _cachedGuests!) guest.id!: guest};
    final result = await _indexed!.readGiftPage(WebGiftPageQuery(
      offset: query.offset,
      limit: query.limit,
      isReceived: query.isReceived,
      eventType: query.category == 'all' ? null : query.category,
      guestNames: {
        for (final entry in guestById.entries) entry.key: entry.value.name
      },
      searchQuery: query.searchQuery,
      includeSummary: query.includeSummary,
    ));
    final page = result.rows.map(Gift.fromMap).toList(growable: false);
    return GiftListPage(
      query: query,
      gifts: page,
      guests: {
        for (final id in page.map((gift) => gift.guestId).toSet())
          if (guestById[id] case final guest?) id: guest,
      },
      totalCount: result.totalCount,
      totalAmount: result.totalAmount,
    );
  }

  Future<Gift?> getGiftById(int id) async {
    await _ensureInitialized();
    final row = await _indexed!.readById('gifts', id);
    return row == null ? null : Gift.fromMap(row);
  }

  Future<List<Gift>> getGiftsByGuest(int id) async {
    await _ensureInitialized();
    return (await _indexed!.readByIndex('gifts', 'byGuestId', id))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  Future<List<Gift>> getGiftsByEventBook(int id) async {
    await _ensureInitialized();
    return (await _indexed!.readByIndex('gifts', 'byEventBookId', id))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  Future<List<Gift>> getRecentGifts({int limit = 10}) async {
    await _ensureInitialized();
    return (await _indexed!.readRecentGifts(limit))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  Future<int> updateGift(Gift gift);
  Future<void> linkGiftRecordsAtomic(int first, int second);

  /// 逐条读取 IndexedDB 礼金，统计期间只保留聚合结果，不构造全量模型。
  Future<StatisticsOverview> getStatisticsOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) async {
    await _ensureInitialized();
    final storage = _indexed ?? (throw StateError('IndexedDB 尚未初始化'));
    final revision = (await storage.readMetadata()).revision;
    final clock = _statisticsClockForTesting?.call() ?? DateTime.now();
    final key = (
      revision,
      clock.year * 12 + clock.month,
      selectedYear,
      selectedCategory,
      recentLimit.clamp(0, 100),
    );
    final cached = _statisticsCache.remove(key);
    if (cached != null) {
      _statisticsCache[key] = cached;
      return cached;
    }
    final pending = _statisticsPending[key];
    if (pending != null) return pending;

    final work = _computeOverview(
      storage,
      selectedYear: selectedYear,
      selectedCategory: selectedCategory,
      recentLimit: key.$5,
    );
    _statisticsPending[key] = work;
    try {
      final result = await work;
      if ((await storage.readMetadata()).revision == revision) {
        _statisticsCache[key] = result;
        if (_statisticsCache.length > _statisticsCacheLimit) {
          _statisticsCache.remove(_statisticsCache.keys.first);
        }
      }
      return result;
    } finally {
      if (identical(_statisticsPending[key], work)) {
        _statisticsPending.remove(key);
      }
    }
  }

  Future<StatisticsOverview> _computeOverview(
    WebIndexedLedgerStorage storage, {
    required int? selectedYear,
    required String? selectedCategory,
    required int recentLimit,
  }) async {
    const computation = StatisticsComputationService();
    final accumulator = computation.createOverviewAccumulator(
      guests: const [],
      selectedYear: selectedYear,
      selectedCategory: selectedCategory,
      recentLimit: recentLimit,
    );
    await storage.scanGifts(accumulator.addRow);
    final guests = await Future.wait(
      accumulator.requiredGuestIds.map(getGuestById),
    );
    accumulator.addGuests(guests.whereType<Guest>());
    return accumulator.build();
  }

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

typedef _StatisticsOverviewKey = (int, int, int?, String?, int);
