import 'dart:async';

import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';

import '../widgets/app_refresh.dart';

import '../models/gift.dart';
import '../models/guest.dart';
import '../services/storage_service.dart';
import '../services/security_service.dart';
import '../services/statistics_computation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/chart_widgets.dart';
import '../widgets/empty_state.dart';
import '../widgets/orbit_map.dart';
import '../utils/security_unlock.dart';
import '../widgets/insight_card.dart';

abstract class StatisticsStorage {
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
  Future<List<Gift>> getAllGifts();
  Future<List<Guest>> getAllGuests();
}

abstract class StatisticsOverviewStorage {
  Future<StatisticsOverview> getOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  });
}

class _StatisticsStorageAdapter
    implements StatisticsStorage, StatisticsOverviewStorage {
  _StatisticsStorageAdapter(this._storageService);

  final StorageService _storageService;

  @override
  void addListener(VoidCallback listener) =>
      _storageService.addListener(listener);

  @override
  Future<List<Gift>> getAllGifts() => _storageService.getAllGifts();

  @override
  Future<List<Guest>> getAllGuests() => _storageService.getAllGuests();

  @override
  Future<StatisticsOverview> getOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) =>
      _storageService.getStatisticsOverview(
        selectedYear: selectedYear,
        selectedCategory: selectedCategory,
        recentLimit: recentLimit,
      );

  @override
  void removeListener(VoidCallback listener) =>
      _storageService.removeListener(listener);
}

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({
    super.key,
    this.storageService,
  });

  final StatisticsStorage? storageService;

  @override
  StatisticsScreenState createState() => StatisticsScreenState();
}

class StatisticsScreenState extends State<StatisticsScreen> {
  late final StatisticsStorage _db;
  final SecurityService _securityService = SecurityService();
  StatisticsOverview? _overview;
  String? _selectedCategory;
  List<int> _availableYears = [];
  int? _selectedYear;
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  int _loadVersion = 0;
  String? _loadError;

  // 智能洞察数据
  List<InsightData> _insights = const [];
  Timer? _dataChangeDebounce;
  bool _isVisible = true;
  bool _hasResolvedVisibility = false;

  @override
  void initState() {
    super.initState();
    _db = widget.storageService ?? _StatisticsStorageAdapter(StorageService());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = TickerMode.of(context);
    if (_hasResolvedVisibility && isVisible == _isVisible) return;
    _hasResolvedVisibility = true;
    _isVisible = isVisible;
    if (_isVisible) {
      // 仅可见时订阅全局数据变化；返回页面时一次性读取最新快照。
      _db.addListener(_onDataChanged);
      _loadData();
    } else {
      _dataChangeDebounce?.cancel();
      _db.removeListener(_onDataChanged);
    }
  }

  /// StorageService 数据变化时的回调
  void _onDataChanged() {
    if (!_isVisible) return;
    _dataChangeDebounce?.cancel();
    _dataChangeDebounce = Timer(const Duration(milliseconds: 80), () {
      if (mounted) _loadData();
    });
  }

  @override
  void dispose() {
    _dataChangeDebounce?.cancel();
    _db.removeListener(_onDataChanged);
    super.dispose();
  }

  Future<void> _loadData({
    bool showLoading = false,
    bool throwOnError = false,
    int? requestedYear,
    String? requestedCategory,
    bool useRequestedYear = false,
    bool useRequestedCategory = false,
  }) async {
    if (!mounted) return;
    final version = ++_loadVersion;
    if (!throwOnError && (showLoading || !_hasLoadedOnce) && !_isLoading) {
      setState(() => _isLoading = true);
    }

    try {
      final year = useRequestedYear ? requestedYear : _selectedYear;
      final category =
          useRequestedCategory ? requestedCategory : _selectedCategory;
      final storage = _db;
      final overview = storage is StatisticsOverviewStorage
          ? await (storage as StatisticsOverviewStorage).getOverview(
              selectedYear: year,
              selectedCategory: category,
            )
          : const StatisticsComputationService().buildOverview(
              gifts: await storage.getAllGifts(),
              guests: await storage.getAllGuests(),
              selectedYear: year,
              selectedCategory: category,
            );
      if (!mounted || version != _loadVersion) return;

      if (mounted) {
        setState(() {
          _overview = overview;
          _availableYears = overview.availableYears;
          _selectedYear = overview.selectedYear;
          _selectedCategory = overview.categories.any(
            (item) => item.category == category,
          )
              ? category
              : null;
          _insights = overview.insights
              .map((insight) => InsightData(
                    title: insight.title,
                    value: insight.value,
                    description: insight.description,
                    icon: insight.icon,
                  ))
              .toList(growable: false);
          _hasLoadedOnce = true;
          _isLoading = false;
          _loadError = null;
        });
      }
    } catch (e) {
      debugPrint('加载统计数据失败：$e');
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _isLoading = false;
        _loadError = '统计数据加载失败，请下拉刷新重试。';
      });
      if (throwOnError) rethrow;
    }
  }

  // 公开的刷新方法
  void refreshData() {
    if (_isVisible) {
      _loadData(
        requestedYear: _selectedYear,
        requestedCategory: _selectedCategory,
        useRequestedYear: true,
        useRequestedCategory: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    final categoryData = overview?.categories
            .map((value) => CategoryData(
                  name: value.category,
                  received: value.received,
                  given: value.sent,
                  count: value.recordCount,
                ))
            .toList(growable: false) ??
        const <CategoryData>[];
    return Scaffold(
      body: SafeArea(
        child: _isLoading
            ? const LoadingWidget(message: '加载统计数据...')
            : AppRefresh(
                onRefresh: () => _loadData(throwOnError: true),
                child: SingleChildScrollView(
                  physics: AppRefresh.physics,
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 简化的头部
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '统计分析',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '数据概览与往来详情',
                                  style: TextStyle(
                                    color:
                                        AppTheme.colors(context).textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // 安全锁按钮
                          ValueListenableBuilder<bool>(
                            valueListenable: _securityService.isUnlocked,
                            builder: (context, isUnlocked, child) {
                              return Container(
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: isUnlocked
                                      ? AppTheme.colors(context)
                                          .primary
                                          .withValues(alpha: 0.08)
                                      : AppTheme.colors(context).surfaceVariant,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: IconButton(
                                  onPressed: () async {
                                    if (isUnlocked) {
                                      _securityService.lock();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('金额和姓名已隐藏'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                    } else {
                                      await _securityService
                                          .ensureUnlocked(context);
                                    }
                                  },
                                  icon: Icon(
                                    isUnlocked
                                        ? Icons.visibility_rounded
                                        : Icons.visibility_off_rounded,
                                    size: 20,
                                    color: isUnlocked
                                        ? AppTheme.colors(context).primary
                                        : AppTheme.colors(context)
                                            .textSecondary,
                                  ),
                                ),
                              );
                            },
                          ),
                          _buildYearSelector(),
                        ],
                      ),
                      const SizedBox(height: AppTheme.spacingL),
                      if (_loadError != null) ...[
                        Material(
                          color: AppTheme.colors(context)
                              .error
                              .withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _loadError!,
                                    style: TextStyle(
                                      color: AppTheme.colors(context).error,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: refreshData,
                                  child: const Text('重试'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.spacingM),
                      ],
                      if (overview == null || overview.categories.isEmpty)
                        EmptyStateWidget(
                          data: EmptyStates.noStatistics(),
                          animate: false,
                        )
                      else ...[
                        // 智能洞察卡片 - 数据足够时才显示
                        if (overview.allTimeRecordCount >= 3) ...[
                          InsightCard(
                            insights: _insights,
                            animationDelay: const Duration(milliseconds: 200),
                          ),
                          const SizedBox(height: AppTheme.spacingL),
                        ],
                        // 分类对称柱状图
                        SymmetryBarChart(
                          gifts: const [],
                          summaries: categoryData,
                          selectedCategory: _selectedCategory,
                          onCategorySelected: _selectCategory,
                        ),
                        const SizedBox(height: AppTheme.spacingL),
                        // 选中分类的详细流水 (Orbit Map)
                        if (_selectedCategory != null)
                          _buildCategoryDetailSection()
                        else
                          _buildPlaceholderHint(),
                      ],
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  void _selectCategory(String? category) {
    _loadData(
      requestedYear: _selectedYear,
      requestedCategory: category,
      useRequestedYear: true,
      useRequestedCategory: true,
    );
  }

  Widget _buildYearSelector() {
    if (_availableYears.isEmpty) return const SizedBox.shrink();

    // 使用固定宽度确保菜单和按钮完全对齐，且切换年份时不会跳动
    const double selectorWidth = 118.0;

    return Theme(
      data: Theme.of(context).copyWith(
        hoverColor: Colors.transparent,
        splashColor: AppTheme.colors(context).primary.withValues(alpha: 0.05),
        highlightColor: Colors.transparent,
      ),
      child: AppMenuButton<int>(
        initialValue: _selectedYear ?? -1,
        // 使用 -1 作为"全部年份"的哨兵值，确保回调一定会被触发
        onSelected: (int value) {
          final year = value == -1 ? null : value;
          _loadData(
            requestedYear: year,
            requestedCategory: null,
            useRequestedYear: true,
            useRequestedCategory: true,
          );
        },
        tooltip: '选择年份',
        itemBuilder: (context) => [
          PopupMenuItem<int>(
            value: -1,
            height: 44,
            child: Builder(
                builder: (context) => Row(
                      children: [
                        Icon(
                          Icons.all_inclusive_rounded,
                          size: 16,
                          color: _selectedYear == null
                              ? AppTheme.colors(context).primary
                              : AppTheme.colors(context).textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '全部年份',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: _selectedYear == null
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedYear == null
                                  ? AppTheme.colors(context).primary
                                  : AppTheme.colors(context).textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )),
          ),
          ..._availableYears.map(
            (year) => PopupMenuItem<int>(
                value: year,
                height: 44,
                child: Builder(
                  builder: (context) => Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: _selectedYear == year
                            ? AppTheme.colors(context).primary
                            : AppTheme.colors(context).textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$year年',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedYear == year
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _selectedYear == year
                                ? AppTheme.colors(context).primary
                                : AppTheme.colors(context).textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                )),
          ),
        ],
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: selectorWidth, // 固定按钮宽度
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _selectedYear == null
                ? AppTheme.colors(context).surface
                : AppTheme.colors(context).primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _selectedYear == null
                  ? AppTheme.colors(context)
                      .textSecondary
                      .withValues(alpha: 0.1)
                  : AppTheme.colors(context).primary.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 16,
                      color: _selectedYear == null
                          ? AppTheme.colors(context).textSecondary
                          : AppTheme.colors(context).primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _selectedYear == null ? '全部' : '$_selectedYear',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _selectedYear == null
                              ? AppTheme.colors(context).textPrimary
                              : AppTheme.colors(context).primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: _selectedYear == null
                    ? AppTheme.colors(context)
                        .textSecondary
                        .withValues(alpha: 0.5)
                    : AppTheme.colors(context).primary.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建选中分类的详情区域 (使用 OrbitMap)
  Widget _buildCategoryDetailSection() {
    final overview = _overview;
    if (overview == null || overview.categoryRecordCount == 0) {
      return const SizedBox();
    }

    return Container(
      margin: const EdgeInsets.only(top: AppTheme.spacingM),
      padding: const EdgeInsets.all(20), // 添加内边距防止溢出
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: OrbitMap(
        category: _selectedCategory!,
        gifts: overview.recentCategoryGifts,
        guestMap: overview.guestMap,
        totalAmount: overview.categoryTotalAmount,
        recordCount: overview.categoryRecordCount,
        onClose: () {
          _selectCategory(null);
        },
      ),
    );
  }

  Widget _buildPlaceholderHint() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: AppTheme.spacingM),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.colors(context).primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.touch_app_rounded,
              size: 24,
              color: AppTheme.colors(context).primary,
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '查看详细人情往来',
                style: TextStyle(
                  color: AppTheme.colors(context).textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '点击上方图表分类展开详情',
                style: TextStyle(
                  color: AppTheme.colors(context).textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
