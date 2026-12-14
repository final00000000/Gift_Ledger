import 'package:flutter/foundation.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/ledger/gift_list_page.dart';
import '../models/guest.dart';
import '../models/ledger/statistics_overview.dart';
import 'app_settings_service.dart';
import 'event_book_service.dart';
import 'gift_service.dart';
import 'guest_service.dart';
import 'pending_service.dart';
import 'stats_service.dart';

/// 跨平台存储统一入口：原生端使用 SQLite，Web 端使用单键账本快照。
/// 将读写委托给领域服务，并在成功写入后统一合并变更通知。
/// 继承 ChangeNotifier，供界面通过 Provider 监听数据变化。
class StorageService extends ChangeNotifier {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final _settingsService = AppSettingsService();
  final _eventBookService = const EventBookService();
  final _giftService = const GiftService();
  final _guestService = const GuestService();
  final _pendingService = const PendingService();
  final _statsService = const StatsService();

  // 防抖通知：避免短时间内多次通知
  bool _isNotifying = false;

  /// 通知数据变更（带防抖）
  void _notifyDataChanged() {
    if (_isNotifying) return;
    _isNotifying = true;

    // 使用 microtask 合并多个连续的通知
    Future.microtask(() {
      if (_isNotifying) {
        notifyListeners();
        _isNotifying = false;
      }
    });
  }

  /// 新领域服务完成一次原子提交后统一刷新，避免批量操作逐条通知。
  void recordExternalChange() => _notifyDataChanged();

  // 联系人读写
  Future<int> insertGuest(Guest guest) async {
    final result = await _guestService.insertGuest(guest);
    _notifyDataChanged();
    return result;
  }

  Future<List<Guest>> getAllGuests() {
    return _guestService.getAllGuests();
  }

  Future<Guest?> getGuestById(int id) {
    return _guestService.getGuestById(id);
  }

  Future<Guest?> getGuestByName(String name) {
    return _guestService.getGuestByName(name);
  }

  Future<int> updateGuest(Guest guest) async {
    final result = await _guestService.updateGuest(guest);
    _notifyDataChanged();
    return result;
  }

  Future<int> deleteGuest(int id) async {
    final result = await _guestService.deleteGuest(id);
    _notifyDataChanged();
    return result;
  }

  Future<int> insertEventBook(EventBook eventBook) async {
    final result = await _eventBookService.insertEventBook(eventBook);
    _notifyDataChanged();
    return result;
  }

  Future<List<EventBook>> getAllEventBooks() {
    return _eventBookService.getAllEventBooks();
  }

  Future<EventBook?> getEventBookById(int id) {
    return _eventBookService.getEventBookById(id);
  }

  Future<int> updateEventBook(EventBook eventBook) async {
    final result = await _eventBookService.updateEventBook(eventBook);
    _notifyDataChanged();
    return result;
  }

  Future<int> deleteEventBook(int id) async {
    final result = await _eventBookService.deleteEventBook(id);
    _notifyDataChanged();
    return result;
  }

  // 礼金记录读写
  Future<int> insertGift(Gift gift) async {
    final result = await _giftService.insertGift(gift);
    _notifyDataChanged();
    return result;
  }

  Future<void> insertGiftsBatch(List<Gift> gifts) async {
    await _giftService.insertGiftsBatch(gifts);
    _notifyDataChanged();
  }

  /// 将礼金及其联系人在同一事务中保存，成功后只通知一次。
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) async {
    final count = await _giftService.insertGiftEntries(gifts, guests);
    _notifyDataChanged();
    return count;
  }

  Future<List<Gift>> getAllGifts() {
    return _giftService.getAllGifts();
  }

  Future<GiftListPage> getGiftPage(GiftListQuery query) {
    return _giftService.getGiftPage(query);
  }

  Future<List<Gift>> getGiftsByGuest(int guestId) {
    return _giftService.getGiftsByGuest(guestId);
  }

  Future<List<Gift>> getGiftsByEventBook(int eventBookId) {
    return _giftService.getGiftsByEventBook(eventBookId);
  }

  Future<List<Gift>> getRecentGifts({int limit = 10}) {
    return _giftService.getRecentGifts(limit: limit);
  }

  Future<int> updateGift(Gift gift) async {
    final result = await _giftService.updateGift(gift);
    _notifyDataChanged();
    return result;
  }

  Future<int> deleteGift(int id) async {
    final result = await _giftService.deleteGift(id);
    _notifyDataChanged();
    return result;
  }

  Future<double> getEventBookReceivedTotal(int eventBookId) {
    return _eventBookService.getEventBookReceivedTotal(eventBookId);
  }

  Future<double> getEventBookSentTotal(int eventBookId) {
    return _eventBookService.getEventBookSentTotal(eventBookId);
  }

  Future<int> getEventBookGiftCount(int eventBookId) {
    return _eventBookService.getEventBookGiftCount(eventBookId);
  }

  Future<Map<int, int>> getEventBookGiftCounts(List<int> eventBookIds) {
    return _eventBookService.getEventBookGiftCounts(eventBookIds);
  }

  Future<bool> getStatsIncludeEventBooks() async {
    return _settingsService.getStatsIncludeEventBooks();
  }

  Future<void> setStatsIncludeEventBooks(bool value) async {
    await _settingsService.setStatsIncludeEventBooks(value);
    _notifyDataChanged();
  }

  Future<bool> getEventBooksEnabled() async {
    return _settingsService.getEventBooksEnabled();
  }

  Future<void> setEventBooksEnabled(bool value) async {
    await _settingsService.setEventBooksEnabled(value);
    _notifyDataChanged();
  }

  Future<bool> getShowHomeAmounts() async {
    return _settingsService.getShowHomeAmounts();
  }

  Future<void> setShowHomeAmounts(bool value) async {
    await _settingsService.setShowHomeAmounts(value);
    _notifyDataChanged();
  }

  // 统计
  Future<double> getTotalReceived({bool includeEventBooks = true}) {
    return _statsService.getTotalReceived(includeEventBooks: includeEventBooks);
  }

  Future<double> getTotalSent({bool includeEventBooks = true}) {
    return _statsService.getTotalSent(includeEventBooks: includeEventBooks);
  }

  Future<Map<int, double>> getGuestReceivedTotals(
      {bool includeEventBooks = true}) {
    return _statsService.getGuestReceivedTotals(
        includeEventBooks: includeEventBooks);
  }

  Future<Map<int, double>> getGuestSentTotals({bool includeEventBooks = true}) {
    return _statsService.getGuestSentTotals(
        includeEventBooks: includeEventBooks);
  }

  // 需要原子提交的组合操作
  Future<void> saveGiftWithGuest(Gift gift, Guest guest) async {
    await _giftService.saveGiftWithGuest(gift, guest);
    _notifyDataChanged();
  }

  // 还礼追踪方法
  Future<List<Gift>> getUnreturnedGifts({bool includeEventBooks = true}) {
    return _pendingService.getUnreturnedGifts(
        includeEventBooks: includeEventBooks);
  }

  Future<List<Gift>> getPendingReceipts({bool includeEventBooks = true}) {
    return _pendingService.getPendingReceipts(
        includeEventBooks: includeEventBooks);
  }

  Future<int> updateReturnStatus(int giftId,
      {required bool isReturned, int? relatedRecordId}) async {
    final result = await _pendingService.updateReturnStatus(
      giftId,
      isReturned: isReturned,
      relatedRecordId: relatedRecordId,
    );
    _notifyDataChanged();
    return result;
  }

  Future<int> incrementRemindedCount(int giftId) async {
    final result = await _pendingService.incrementRemindedCount(giftId);
    _notifyDataChanged();
    return result;
  }

  Future<void> linkGiftRecords(int giftId1, int giftId2) async {
    await _pendingService.linkGiftRecords(giftId1, giftId2);
    _notifyDataChanged();
  }

  Future<int> getPendingCount({bool includeEventBooks = true}) {
    return _pendingService.getPendingCount(
        includeEventBooks: includeEventBooks);
  }

  /// 启动时执行常用查询并初始化存储，本层不缓存查询结果。
  /// 由应用启动流程异步调用。
  Future<void> warmup() async {
    try {
      // 并行执行常用数据和配置查询。
      await Future.wait([
        getAllGuests(),
        getRecentGifts(limit: 20),
        getStatsIncludeEventBooks(),
        getEventBooksEnabled(),
      ]);

      debugPrint('✅ 数据库预热完成');
    } catch (e) {
      debugPrint('⚠️ 数据库预热失败: $e');
    }
  }

  // ==================== 由各平台存储实现的聚合统计 ====================

  /// 按月份统计收礼/送礼总额，由各平台存储实现聚合。
  Future<Map<String, double>> getMonthlyStats(int year, int month) {
    return _statsService.getMonthlyStats(year, month);
  }

  /// 获取最常见的金额（SQL 聚合）
  Future<double?> getMostCommonAmount() {
    return _statsService.getMostCommonAmount();
  }

  /// 获取最频繁的联系人（SQL 聚合）
  Future<Map<String, dynamic>?> getMostFrequentContact() {
    return _statsService.getMostFrequentContact();
  }

  /// 按年份统计（SQL 聚合）
  Future<Map<String, double>> getYearlyStats(int year) {
    return _statsService.getYearlyStats(year);
  }

  Future<StatisticsOverview> getStatisticsOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) =>
      _statsService.getOverview(
        selectedYear: selectedYear,
        selectedCategory: selectedCategory,
        recentLimit: recentLimit,
      );

  Future<bool> getDefaultIsReceived() =>
      _settingsService.getDefaultIsReceived();

  Future<void> setDefaultIsReceived(bool value) =>
      _settingsService.setDefaultIsReceived(value);
}
