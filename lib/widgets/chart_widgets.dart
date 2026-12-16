import '../utils/money_format.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/gift.dart';
import 'privacy_aware_text.dart';

export 'charts/balance_bar_chart.dart';

part 'charts/stat_list_item.dart';

/// 分类数据模型
class CategoryData {
  final String name;
  final double received;
  final double given;
  final int count;

  CategoryData({
    required this.name,
    required this.received,
    required this.given,
    this.count = 0,
  });

  double get balance => received - given;
}

/// 对称柱状图 - 类似 React 组件的设计
/// 收入向上显示，支出向下显示
class SymmetryBarChart extends StatefulWidget {
  final List<Gift> gifts;
  final List<CategoryData>? summaries;
  final String? selectedCategory;
  final ValueChanged<String?>? onCategorySelected;

  const SymmetryBarChart({
    super.key,
    required this.gifts,
    this.summaries,
    this.selectedCategory,
    this.onCategorySelected,
  });

  @override
  State<SymmetryBarChart> createState() => _SymmetryBarChartState();
}

class _SymmetryBarChartState extends State<SymmetryBarChart> {
  List<Gift>? _categoryDataSource;
  List<CategoryData> _categoryDataCache = const [];

  /// 按分类汇总数据
  List<CategoryData> get categoryData {
    if (widget.summaries != null) return widget.summaries!;
    if (identical(_categoryDataSource, widget.gifts)) {
      return _categoryDataCache;
    }
    final map = <String, CategoryData>{};
    for (var gift in widget.gifts) {
      final category = gift.eventType;
      if (!map.containsKey(category)) {
        map[category] = CategoryData(name: category, received: 0, given: 0);
      }
      final current = map[category]!;
      if (gift.isReceived) {
        map[category] = CategoryData(
          name: category,
          received: current.received + gift.amount,
          given: current.given,
        );
      } else {
        map[category] = CategoryData(
          name: category,
          received: current.received,
          given: current.given + gift.amount,
        );
      }
    }
    _categoryDataSource = widget.gifts;
    _categoryDataCache = map.values.toList(growable: false);
    return _categoryDataCache;
  }

  /// 获取分类图标
  IconData getCategoryIcon(String category) {
    switch (category) {
      case '婚礼':
        return Icons.favorite_rounded;
      case '满月':
        return Icons.child_care_rounded;
      case '乔迁':
        return Icons.home_rounded;
      case '生日':
        return Icons.cake_rounded;
      case '丧事':
        return Icons.sentiment_dissatisfied_rounded;
      case '过年':
        return Icons.celebration_rounded;
      default:
        return Icons.card_giftcard_rounded;
    }
  }

  /// 获取分类颜色。暗色采用朱砂、鎏金、青玉等国风配色。
  Color getCategoryColor(String category, [BuildContext? context]) {
    if (context != null && Theme.of(context).brightness == Brightness.dark) {
      switch (category) {
        case '婚礼':
          return const Color(0xFFE8675C); // 朱砂
        case '满月':
          return const Color(0xFFDDB966); // 鎏金
        case '乔迁':
          return const Color(0xFFE3A15C); // 琥珀
        case '生日':
          return const Color(0xFF93CEA0); // 青玉
        case '丧事':
          return const Color(0xFFB8AEA4); // 素灰
        case '过年':
          return const Color(0xFFF07A5E); // 灯笼红
        default:
          return const Color(0xFFC7B9AD); // 暖灰
      }
    }
    switch (category) {
      case '婚礼':
        return const Color(0xFFEC4899); // 粉色
      case '满月':
        return const Color(0xFF0EA5E9); // 天蓝色
      case '乔迁':
        return const Color(0xFFF97316); // 橙色
      case '生日':
        return const Color(0xFF8B5CF6); // 紫色
      case '丧事':
        return const Color(0xFF6B7280); // 灰色
      case '过年':
        return const Color(0xFFEF4444); // 红色
      default:
        return const Color(0xFF64748B); // 默认灰色
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = categoryData;
    if (data.isEmpty) {
      return const SizedBox.shrink();
    }
    final palette = AppTheme.colors(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final receivedColor = dark ? palette.primary : const Color(0xFF6366F1);
    final givenColor = dark ? palette.accent : const Color(0xFFF43F5E);

    // 计算最大值用于比例（使用 fold 简化）
    final maxReceived =
        data.fold<double>(0, (max, d) => d.received > max ? d.received : max);
    final maxGiven =
        data.fold<double>(0, (max, d) => d.given > max ? d.given : max);
    final maxValue = maxReceived > maxGiven ? maxReceived : maxGiven;
    final safeMax = maxValue == 0 ? 1.0 : maxValue;

    // 使用 RepaintBoundary 隔离图表重绘
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        decoration: BoxDecoration(
          // Glassmorphism / Card effect
          color:
              Theme.of(context).cardTheme.color ?? Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).shadowColor.withValues(alpha: 0.08),
              blurRadius: 40,
              offset: const Offset(0, 20),
            ),
          ],
          border: Border.all(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          children: [
            // 标题区域
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                            child: Text(
                          '分类统计',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.colors(context).textPrimary,
                                    letterSpacing: -0.5,
                                  ),
                        )),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: AppTheme.colors(context)
                              .primary
                              .withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Category Overview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.colors(context).textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.5,
                          ),
                    ),
                  ],
                )),
                const SizedBox(width: 12),
                // 右侧：图例 或 重置按钮
                if (widget.selectedCategory != null)
                  GestureDetector(
                    onTap: () => widget.onCategorySelected?.call(null),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.colors(context)
                            .textSecondary
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: AppTheme.colors(context).textSecondary,
                      ),
                    ),
                  )
                else
                  // 颜色图例
                  Row(
                    children: [
                      _buildLegendItem('收礼 ↑', receivedColor),
                      const SizedBox(width: 12),
                      _buildLegendItem('送礼 ↓', givenColor),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingL),

            // 对称柱状图区域
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.elasticOut,
              builder: (context, animValue, child) {
                return SizedBox(
                  height: 160,
                  child: Stack(
                    children: [
                      // 中间基准线
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 80,
                        child: Container(
                          height: 1,
                          color: AppTheme.colors(context).border,
                        ),
                      ),
                      // 柱状图
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: data.map((item) {
                          final isSelected =
                              widget.selectedCategory == item.name;
                          final isUnselected =
                              widget.selectedCategory != null &&
                                  widget.selectedCategory != item.name;

                          return GestureDetector(
                            onTap: () {
                              widget.onCategorySelected?.call(
                                widget.selectedCategory == item.name
                                    ? null
                                    : item.name,
                              );
                            },
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 300),
                              opacity: isUnselected ? 0.25 : 1.0,
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 300),
                                scale: isSelected ? 1.08 : 1.0,
                                child: _buildSymmetryBar(
                                  item,
                                  safeMax,
                                  animValue,
                                  isSelected,
                                  receivedColor,
                                  givenColor,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: AppTheme.spacingM),

            // 分类图标按钮区域
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppTheme.colors(context).border,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: data.map((item) {
                  final isSelected = widget.selectedCategory == item.name;
                  final isUnselected = widget.selectedCategory != null &&
                      widget.selectedCategory != item.name;

                  return GestureDetector(
                    onTap: () {
                      widget.onCategorySelected?.call(
                        widget.selectedCategory == item.name ? null : item.name,
                      );
                    },
                    child: Transform.scale(
                      scale: isSelected ? 1.1 : 1.0,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 300),
                            opacity: isUnselected ? 0.3 : 1.0,
                            child: Icon(
                              getCategoryIcon(item.name),
                              size: 24,
                              color: getCategoryColor(item.name, context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 300),
                            opacity: isUnselected ? 0.3 : 1.0,
                            child: PrivacyAwareText(
                              item.name,
                              mask: '事由',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: isSelected
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                                color: isSelected
                                    ? getCategoryColor(item.name, context)
                                    : AppTheme.colors(context).textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSymmetryBar(
    CategoryData item,
    double maxValue,
    double animationValue,
    bool isSelected,
    Color receivedColor,
    Color givenColor,
  ) {
    final receivedRatio = (item.received / maxValue).clamp(0.0, 1.0);
    final givenRatio = (item.given / maxValue).clamp(0.0, 1.0);

    // 最大柱子高度
    const maxBarHeight = 70.0;
    const barWidth = 28.0;

    return SizedBox(
      width: 50,
      height: 160,
      child: Column(
        children: [
          // 收入柱 (向上)
          SizedBox(
            height: 80,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: barWidth,
                height: maxBarHeight * receivedRatio * animationValue,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      receivedColor.withValues(alpha: 0.65),
                      Color.lerp(receivedColor, Colors.white, 0.18)!,
                    ],
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: receivedColor.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, -4),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
          // 支出柱 (向下)
          SizedBox(
            height: 80,
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: barWidth,
                height: maxBarHeight * givenRatio * animationValue,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(6),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      givenColor.withValues(alpha: 0.65),
                      Color.lerp(givenColor, Colors.white, 0.18)!,
                    ],
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: givenColor.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppTheme.colors(context).textSecondary,
          ),
        ),
      ],
    );
  }
}
