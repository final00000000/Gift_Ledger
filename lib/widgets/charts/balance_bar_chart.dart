import '../../utils/money_format.dart';
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../privacy_aware_text.dart';

/// 保留原有的垂直柱状图 (收支对比)
class BalanceBarChart extends StatelessWidget {
  final double received;
  final double sent;

  const BalanceBarChart({
    super.key,
    required this.received,
    required this.sent,
  });

  @override
  Widget build(BuildContext context) {
    final total = received + sent;
    final maxAmount = (received > sent ? received : sent);
    final safeMax = maxAmount == 0 ? 1.0 : maxAmount;
    final palette = AppTheme.colors(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    // 使用 RepaintBoundary 隔离图表重绘
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingL,
          vertical: AppTheme.spacingL,
        ),
        decoration: BoxDecoration(
          color: AppTheme.colors(context).surface,
          borderRadius: BorderRadius.circular(24),
          // 多层软阴影，营造高级悬浮感
          boxShadow: [
            BoxShadow(
              color: AppTheme.colors(context).shadow.withValues(alpha: 0.02),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: AppTheme.colors(context).shadow.withValues(alpha: 0.01),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '收支对比',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: AppTheme.colors(context).textPrimary,
                            letterSpacing: -0.5,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '最近数据概览',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.colors(context).textSecondary,
                          ),
                    ),
                  ],
                ),
                if (total > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context)
                          .primary
                          .withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.account_balance_wallet_rounded,
                            size: 14,
                            color: AppTheme.colors(context)
                                .primary
                                .withValues(alpha: 0.7)),
                        const SizedBox(width: 6),
                        PrivacyAwareText(
                          '¥${formatMoney(total)}',
                          style: TextStyle(
                            color: AppTheme.colors(context).primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingXL),
            // 带有基准线的图表区域
            Stack(
              children: [
                // 背景基准线
                Positioned.fill(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: List.generate(
                      4,
                      (index) => Container(
                        height: 1,
                        color: AppTheme.colors(context)
                            .border
                            .withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _buildBar(
                        context,
                        label: '收入',
                        amount: received,
                        ratio: received / safeMax,
                        color: palette.primary,
                        topColor: dark
                            ? Color.lerp(palette.primary, Colors.white, 0.18)!
                            : const Color(0xFF67E8F9), // 亮青色
                      ),
                      _buildBar(
                        context,
                        label: '支出',
                        amount: sent,
                        ratio: sent / safeMax,
                        color: palette.accent,
                        topColor: dark
                            ? Color.lerp(palette.accent, Colors.white, 0.18)!
                            : const Color(0xFFFDA4AF), // 亮粉色
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBar(
    BuildContext context, {
    required String label,
    required double amount,
    required double ratio,
    required Color color,
    required Color topColor,
  }) {
    final safeRatio = ratio < 0.05 && amount > 0 ? 0.05 : ratio;

    return Column(
      children: [
        // 金额显示
        PrivacyAwareText(
          amount == 0 ? '0' : '¥${formatMoney(amount)}',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 14),
        // 柱子主体
        TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 1200),
          curve: Curves.elasticOut,
          tween: Tween(begin: 0, end: safeRatio),
          builder: (context, value, child) {
            return Container(
              width: 54,
              height: 160.0 * (value == 0 && amount > 0 ? 0.05 : value),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(27), // 全圆角胶囊
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    color.withValues(alpha: 0.8),
                    color,
                    topColor,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // 内部高光 (Inner Shine)
                  Positioned(
                    top: 10,
                    left: 8,
                    right: 8,
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.35),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        // 标签
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: 0.9),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}
