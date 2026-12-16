import 'package:gift_ledger/widgets/app_dialog.dart';
import '../utils/money_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'dart:math' as math;
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/gift_list_page.dart';
import '../services/storage_service.dart';
import '../services/record_list_computation_service.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import 'add_record_screen.dart';
import '../widgets/attachments/record_attachment_entry.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import '../widgets/privacy_aware_text.dart';
import '../widgets/privacy/privacy_detail_row.dart';
import '../widgets/privacy/privacy_search_field.dart';
import '../widgets/records/record_summary_card.dart';
import '../widgets/app_refresh.dart';

part '../widgets/records/record_list_details.dart';

abstract class RecordListStorage {
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
  Future<List<Gift>> getAllGifts();
  Future<List<Guest>> getAllGuests();
  Future<int> deleteGift(int id);
}

abstract class PagedRecordListStorage {
  Future<GiftListPage> getGiftPage(GiftListQuery query);
}

class _RecordListStorageAdapter
    implements RecordListStorage, PagedRecordListStorage {
  _RecordListStorageAdapter(this._storageService);

  final StorageService _storageService;

  @override
  void addListener(VoidCallback listener) =>
      _storageService.addListener(listener);

  @override
  Future<int> deleteGift(int id) => _storageService.deleteGift(id);

  @override
  Future<List<Gift>> getAllGifts() => _storageService.getAllGifts();

  @override
  Future<GiftListPage> getGiftPage(GiftListQuery query) =>
      _storageService.getGiftPage(query);

  @override
  Future<List<Guest>> getAllGuests() => _storageService.getAllGuests();

  @override
  void removeListener(VoidCallback listener) =>
      _storageService.removeListener(listener);
}

class RecordListScreen extends StatefulWidget {
  final bool? isReceived; // null = 显示全部记录
  final RecordListStorage? storageService;

  const RecordListScreen({
    super.key,
    this.isReceived,
    this.storageService,
  });

  @override
  State<RecordListScreen> createState() => _RecordListScreenState();
}

class _RecordListScreenState extends State<RecordListScreen>
    with SingleTickerProviderStateMixin {
  static const double _expandedAppBarHeight = 120.0;
  static const Duration _listAnimationDuration = Duration(milliseconds: 360);
  static const double _listItemInterval = 0.035;
  static const double _listItemWindow = 0.22;

  late final RecordListStorage _db;
  final SecurityService _securityService = SecurityService();
  final TextEditingController _searchController = TextEditingController();

  // 搜索防抖定时器
  Timer? _debounceTimer;

  /// 验证安全锁，返回是否通过验证（统一入口）
  Future<bool> _verifySecurityLock() =>
      _securityService.ensureUnlocked(context);

  List<Gift> _filteredGifts = [];
  Map<int, Guest> _guestMap = {};
  String _selectedCategory = 'all';
  String _searchQuery = '';
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  int _loadGeneration = 0;
  String? _loadError;
  double _filteredTotalAmount = 0;
  int _filteredCount = 0;
  int _loadedOffset = 0;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  String? _loadMoreError;
  List<Gift>? _monthHeaderSource;
  Map<int, String> _monthHeaderCache = const {};
  int? _monthHeaderAppendFrom;
  static const int _pageSize = 80;

  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _db = widget.storageService ?? _RecordListStorageAdapter(StorageService());
    _animationController = AnimationController(
      vsync: this,
      duration: _listAnimationDuration,
    );
    // 监听 StorageService 变化，自动刷新数据
    _db.addListener(_onDataChanged);
    _loadData();
    _searchController.addListener(_onSearchChanged);
  }

  /// StorageService 数据变化时的回调
  void _onDataChanged() {
    if (mounted) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _db.removeListener(_onDataChanged);
    _animationController.dispose();
    _searchController.dispose();
    _debounceTimer?.cancel(); // 取消防抖定时器
    super.dispose();
  }

  Future<void> _loadData({bool throwOnError = false}) async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    _isLoadingMore = false;
    _loadMoreError = null;
    if (!_hasLoadedOnce && !_isLoading) {
      setState(() => _isLoading = true);
    }
    try {
      final page = await _getGiftPage(GiftListQuery(
        isReceived: widget.isReceived,
        category: _selectedCategory,
        searchQuery: _searchQuery,
        offset: 0,
        limit: _pageSize,
      ));
      if (!mounted || generation != _loadGeneration) return;
      final firstLoad = !_hasLoadedOnce;
      setState(() {
        _filteredGifts = page.gifts;
        _monthHeaderSource = null;
        _monthHeaderCache = <int, String>{};
        _monthHeaderAppendFrom = null;
        _guestMap = page.guests;
        _filteredTotalAmount = page.totalAmount;
        _filteredCount = page.totalCount;
        _loadedOffset = page.gifts.length;
        _hasMore = page.gifts.length < page.totalCount;
        _hasLoadedOnce = true;
        _isLoading = false;
        _loadError = null;
      });
      if (firstLoad) _animationController.forward(from: 0);
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        if (!_hasLoadedOnce) _loadError = '暂时无法载入记录，请重试。';
      });
      if (throwOnError) rethrow;
    }
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();

    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _searchQuery = _searchController.text.trim().toLowerCase();
        });
        _recomputeFilteredState();
      }
    });
  }

  void _recomputeFilteredState() {
    _loadData();
  }

  Future<GiftListPage> _getGiftPage(GiftListQuery query) async {
    final storage = _db;
    if (storage is PagedRecordListStorage) {
      return (storage as PagedRecordListStorage).getGiftPage(query);
    }
    final results = await Future.wait<Object?>([
      storage.getAllGifts(),
      storage.getAllGuests(),
    ]);
    final snapshot = const RecordListComputationService().buildSnapshot(
      gifts: results[0] as List<Gift>,
      guests: results[1] as List<Guest>,
      isReceived: query.isReceived,
      selectedCategory: query.category ?? 'all',
      searchQuery: query.searchQuery,
    );
    final start = query.offset.clamp(0, snapshot.filteredCount);
    final end = (start + query.limit).clamp(start, snapshot.filteredCount);
    return GiftListPage(
      query: query,
      gifts: snapshot.filteredGifts.sublist(start, end),
      guests: snapshot.guestMap,
      totalCount: query.includeSummary ? snapshot.filteredCount : 0,
      totalAmount: query.includeSummary ? snapshot.filteredTotalAmount : 0,
    );
  }

  Map<int, String> _getMonthHeaders() {
    if (identical(_monthHeaderSource, _filteredGifts)) {
      return _monthHeaderCache;
    }
    final previous = _monthHeaderSource;
    // 连续分页只补算新增记录，避免每页追加都重扫已加载列表。
    final canAppend = previous != null &&
        _monthHeaderAppendFrom == previous.length &&
        previous.length < _filteredGifts.length;
    final headers = canAppend ? _monthHeaderCache : <int, String>{};
    final start = canAppend ? previous.length : 0;
    String? currentMonth = start > 0
        ? DateFormat('yyyy年MM月').format(_filteredGifts[start - 1].date)
        : null;
    for (var index = start; index < _filteredGifts.length; index++) {
      final month = DateFormat('yyyy年MM月').format(_filteredGifts[index].date);
      if (month != currentMonth) {
        headers[index] = month;
        currentMonth = month;
      }
    }
    _monthHeaderSource = _filteredGifts;
    _monthHeaderCache = headers;
    _monthHeaderAppendFrom = null;
    return headers;
  }

  Future<void> _loadNextPage() async {
    if (!_hasMore || _isLoading || _isLoadingMore || !mounted) return;
    final generation = _loadGeneration;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });
    try {
      final page = await _getGiftPage(GiftListQuery(
        isReceived: widget.isReceived,
        category: _selectedCategory,
        searchQuery: _searchQuery,
        offset: _loadedOffset,
        limit: _pageSize,
        includeSummary: false,
      ));
      if (!mounted || generation != _loadGeneration) return;
      final oldGifts = _filteredGifts;
      final canExtendHeaders = identical(_monthHeaderSource, oldGifts);
      setState(() {
        _loadMoreError = null;
        if (page.gifts.isEmpty) {
          _hasMore = false;
          return;
        }
        _filteredGifts = [..._filteredGifts, ...page.gifts];
        if (canExtendHeaders) _monthHeaderAppendFrom = oldGifts.length;
        _guestMap = {..._guestMap, ...page.guests};
        _loadedOffset += page.gifts.length;
        _hasMore = _loadedOffset < _filteredCount;
      });
    } catch (_) {
      if (mounted && generation == _loadGeneration) {
        setState(() => _loadMoreError = '载入更多记录失败，请重试。');
      }
    } finally {
      if (generation == _loadGeneration && mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  /// 获取主题色，null 时使用默认主题
  Color _getAccentColor() {
    if (widget.isReceived == null) return AppTheme.colors(context).primary;
    return widget.isReceived!
        ? AppTheme.colors(context).primary
        : AppTheme.colors(context).accent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.colors(context).background,
      body: AppRefresh(
        onRefresh: () => _loadData(throwOnError: true),
        edgeOffset: MediaQuery.paddingOf(context).top + _expandedAppBarHeight,
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            final vertical =
                notification.metrics.axisDirection == AxisDirection.down ||
                    notification.metrics.axisDirection == AxisDirection.up;
            if (notification.depth == 0 &&
                vertical &&
                _loadMoreError == null &&
                notification.metrics.extentAfter < 600) {
              _loadNextPage();
            }
            return false;
          },
          child: CustomScrollView(
            physics: AppRefresh.physics,
            slivers: [
              _buildSliverAppBar(),
              _buildSummaryHeader(),
              _buildSearchBar(),
              _buildCategoryFilter(),
              _buildRecordList(),
            ],
          ),
        ),
      ),
    );
  }

  // 新增统计头部 Widget
  Widget _buildSummaryHeader() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppTheme.spacingL, AppTheme.spacingM, AppTheme.spacingL, 0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _getAccentColor().withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$_filteredCount 笔记录',
                style: TextStyle(
                  color: _getAccentColor(),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const Spacer(),
            Text(
              '总计 ',
              style: TextStyle(
                color: AppTheme.colors(context)
                    .textSecondary
                    .withValues(alpha: 0.7),
                fontSize: 13,
              ),
            ),
            PrivacyAwareText(
              '¥${formatMoney(_filteredTotalAmount)}',
              style: TextStyle(
                color: AppTheme.colors(context).textPrimary,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar() {
    // 根据 isReceived 状态决定标题和颜色
    final String title;
    final Color barColor;
    if (widget.isReceived == null) {
      title = '全部记录';
      barColor = AppTheme.colors(context).surfaceVariant;
    } else if (widget.isReceived!) {
      title = '收礼记录';
      barColor = AppTheme.colors(context).primary;
    } else {
      title = '送礼记录';
      barColor = AppTheme.colors(context).accent;
    }

    final barForeground =
        ThemeData.estimateBrightnessForColor(barColor) == Brightness.dark
            ? Colors.white
            : Colors.black;
    return SliverAppBar(
      expandedHeight: _expandedAppBarHeight,
      floating: false,
      pinned: true,
      backgroundColor: barColor,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      foregroundColor: barForeground,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            ThemeData.estimateBrightnessForColor(barColor) == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
        statusBarBrightness: ThemeData.estimateBrightnessForColor(barColor),
        systemNavigationBarColor: AppTheme.colors(context).background,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            Theme.of(context).brightness == Brightness.dark
                ? Brightness.light
                : Brightness.dark,
      ),
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          title,
          style: TextStyle(
            color: barForeground,
            fontWeight: FontWeight.w900,
            fontSize: 24,
          ),
        ),
        centerTitle: false,
        titlePadding: const EdgeInsets.only(left: 60, bottom: 16),
      ),
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: barForeground),
        onPressed: () => Navigator.pop(context),
      ),
    );
  }

  Widget _buildSearchBar() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.colors(context).surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: PrivacySearchField(
            controller: _searchController,
            hasQuery: _searchQuery.isNotEmpty,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilter() {
    // 使用统一的事由类型定义
    final categories = [
      {'id': 'all', 'label': '全部'},
      ...EventTypes.all.map((type) => {'id': type, 'label': type}),
    ];

    return SliverToBoxAdapter(
      child: Container(
        height: 40, // 稍微减小高度
        margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingL),
        child: ListView.separated(
          // 使用 separated 自动处理间距
          scrollDirection: Axis.horizontal,
          itemCount: categories.length,
          separatorBuilder: (context, index) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final category = categories[index];
            final isSelected = _selectedCategory == category['id'];
            final activeColor = _getAccentColor();

            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedCategory = category['id']!;
                });
                _recomputeFilteredState();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                decoration: BoxDecoration(
                  color: isSelected ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? activeColor
                        : AppTheme.colors(context)
                            .textSecondary
                            .withValues(alpha: 0.2),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  category['label']!,
                  style: TextStyle(
                    color: isSelected
                        ? (ThemeData.estimateBrightnessForColor(activeColor) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black)
                        : AppTheme.colors(context).textSecondary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRecordList() {
    if (_isLoading) {
      return const SliverFillRemaining(
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError != null && !_hasLoadedOnce) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _loadData, child: const Text('重试')),
            ]),
          ),
        ),
      );
    }

    if (_filteredGifts.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 64,
                color: AppTheme.colors(context)
                    .textSecondary
                    .withValues(alpha: 0.3),
              ),
              const SizedBox(height: 16),
              Text(
                _searchQuery.isNotEmpty ? '未找到匹配记录' : '暂无记录',
                style: TextStyle(
                  color: AppTheme.colors(context)
                      .textSecondary
                      .withValues(alpha: 0.6),
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final accentColor = _getAccentColor();
    final monthHeaders = _getMonthHeaders();

    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingL,
        vertical: AppTheme.spacingS,
      ),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index == _filteredGifts.length) {
              if (_loadMoreError != null) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: TextButton.icon(
                      onPressed: _loadNextPage,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('载入失败，点击重试'),
                    ),
                  ),
                );
              }
              return _isLoadingMore
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : const SizedBox(height: 56);
            }
            final gift = _filteredGifts[index];
            final guest = _guestMap[gift.guestId];
            final animation = CurvedAnimation(
              parent: _animationController,
              curve: Interval(
                (index * _listItemInterval).clamp(0.0, 1.0),
                math.min(1.0, (index * _listItemInterval) + _listItemWindow),
                curve: Curves.easeOut,
              ),
            );

            return Column(
              children: [
                if (monthHeaders.containsKey(index))
                  _buildMonthHeader(monthHeaders[index]!, accentColor),
                AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(0, 16 * (1 - animation.value)),
                      child: Opacity(
                        opacity: animation.value,
                        child: child,
                      ),
                    );
                  },
                  child: _buildGiftItem(gift, guest),
                ),
              ],
            );
          },
          childCount: _filteredGifts.length + (_hasMore ? 1 : 0),
          addAutomaticKeepAlives: false,
        ),
      ),
    );
  }

  Widget _buildMonthHeader(String monthStr, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.colors(context).surface,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 16,
                  color: accentColor.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 8),
                Text(
                  monthStr,
                  style: TextStyle(
                    color: AppTheme.colors(context).textPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accentColor.withValues(alpha: 0.2),
                    accentColor.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGiftItem(Gift gift, Guest? guest) {
    final itemColor = gift.isReceived
        ? AppTheme.colors(context).primary
        : AppTheme.colors(context).accent;
    final solarDate = DateFormat('MM-dd').format(gift.date);
    final lunarDate = LunarUtils.getLunarDateString(gift.date);

    return RecordSummaryCard(
      gift: gift,
      guest: guest,
      solarDate: solarDate,
      lunarDate: lunarDate,
      itemColor: itemColor,
      onTap: () async {
        if (!await _verifySecurityLock()) return;
        if (!mounted) return;
        _showGiftDetail(gift, guest);
      },
    );
  }

  void _confirmDelete(Gift gift, String guestName) {
    showDialog(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('确认删除'),
        content: PrivacyAwareText(
          '确定要删除这条记录吗？\n\n$guestName · ${gift.eventType}\n¥${formatMoney(gift.amount)}',
          mask: '确定要删除这条记录吗？\n\n金额和姓名已隐藏',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);

              if (!await _verifySecurityLock()) return;
              if (!mounted || !context.mounted) return;

              await _db.deleteGift(gift.id!);
              if (!mounted || !context.mounted) return;

              navigator.pop();
              _loadData();
              messenger.showSnackBar(
                const SnackBar(content: Text('已删除')),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.colors(context).error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
