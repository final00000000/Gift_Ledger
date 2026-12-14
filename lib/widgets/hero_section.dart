import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'animated_counter.dart';

/// 简约风格英雄区组件
/// 柔和配色 + 简洁卡片 + 清晰层次
class HeroSection extends StatelessWidget {
  final double totalReceived;
  final double totalSent;
  final double? receivedTrend;
  final double? sentTrend;
  final List<double>? recentTrend;
  final bool isUnlocked;
  final VoidCallback? onReceivedTap;
  final VoidCallback? onSentTap;

  const HeroSection({
    super.key,
    required this.totalReceived,
    required this.totalSent,
    required this.isUnlocked,
    this.receivedTrend,
    this.sentTrend,
    this.recentTrend,
    this.onReceivedTap,
    this.onSentTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingM,
        vertical: AppTheme.spacingS,
      ),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
        border: Border.all(
          color: AppTheme.goldGlassBorder.withValues(alpha: 0.25),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行
          _buildTitleRow(context),
          const SizedBox(height: 18),
          // 收支数据
          _buildStatsRow(context),
          const SizedBox(height: 14),
          // 净收支
          _buildBalanceRow(context),
        ],
      ),
    );
  }

  /// 标题行
  Widget _buildTitleRow(BuildContext context) {
    return Row(
      children: [
        // 简洁标签
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppTheme.colors(context).primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.account_balance_wallet_rounded,
                color: AppTheme.colors(context).primary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '收支总览',
                style: TextStyle(
                  color: AppTheme.colors(context).primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        // 迷你趋势图
        if (recentTrend != null && recentTrend!.length >= 2)
          _buildMiniChart(context),
      ],
    );
  }

  /// 收支数据行
  Widget _buildStatsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            context,
            title: '收礼总额',
            amount: totalReceived,
            trend: receivedTrend,
            icon: Icons.arrow_downward_rounded,
            onTap: onReceivedTap,
            accentColor: AppTheme.colors(context).primary,
            textColor: AppTheme.colors(context).primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            context,
            title: '送礼总额',
            amount: totalSent,
            trend: sentTrend,
            icon: Icons.arrow_upward_rounded,
            onTap: onSentTap,
            accentColor: AppTheme.colors(context).accent,
            textColor: AppTheme.colors(context).accent,
          ),
        ),
      ],
    );
  }

  /// 统计卡片
  Widget _buildStatCard(
    BuildContext context, {
    required String title,
    required double amount,
    double? trend,
    required IconData icon,
    VoidCallback? onTap,
    required Color accentColor,
    required Color textColor,
  }) {
    final borderRadius = BorderRadius.circular(AppTheme.radiusMedium);

    return Material(
      color: accentColor.withValues(alpha: 0.045),
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(
          color: accentColor.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        splashColor: accentColor.withValues(alpha: 0.1),
        highlightColor: accentColor.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: textColor,
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.colors(context).textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.colors(context).textSecondary,
                      size: 16,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: PrivacyAwareAnimatedCounter(
                  value: amount,
                  isUnlocked: isUnlocked,
                  prefix: '¥',
                  formatter: AnimatedCounter.formatAmount,
                  scaleDown: true,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                  mask: '¥****',
                ),
              ),
              if (trend != null) ...[
                const SizedBox(height: 8),
                _buildTrendBadge(trend, accentColor, textColor),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 趋势徽章
  Widget _buildTrendBadge(double trend, Color accentColor, Color textColor) {
    final isPositive = trend >= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPositive
                ? Icons.trending_up_rounded
                : Icons.trending_down_rounded,
            color: textColor,
            size: 12,
          ),
          const SizedBox(width: 4),
          Text(
            '${isPositive ? '+' : ''}${trend.toStringAsFixed(1)}%',
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// 迷你趋势图
  Widget _buildMiniChart(BuildContext context) {
    if (recentTrend == null || recentTrend!.length < 2) {
      return const SizedBox.shrink();
    }

    final maxValue = recentTrend!.reduce((a, b) => a > b ? a : b);
    final minValue = recentTrend!.reduce((a, b) => a < b ? a : b);
    final range = maxValue - minValue;

    if (range == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      width: 60,
      height: 30,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: CustomPaint(
        painter: _MiniChartPainter(
          data: recentTrend!,
          minValue: minValue,
          range: range,
          lineColor: AppTheme.colors(context).primary,
        ),
      ),
    );
  }

  /// 净收支行
  Widget _buildBalanceRow(BuildContext context) {
    final balance = totalReceived - totalSent;
    final isPositive = balance >= 0;
    final balanceColor = isPositive
        ? AppTheme.colors(context).primary
        : AppTheme.colors(context).accent;
    final dotColor =
        !isUnlocked ? AppTheme.colors(context).textSecondary : balanceColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surfaceVariant.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      child: Row(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '净收支',
                style: TextStyle(
                  color: AppTheme.colors(context).textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PrivacyAwareAnimatedCounter(
                value: balance.abs(),
                isUnlocked: isUnlocked,
                prefix: '${isPositive ? '+' : '-'}¥',
                formatter: AnimatedCounter.formatAmount,
                textAlign: TextAlign.end,
                scaleDown: true,
                style: TextStyle(
                  color: isUnlocked
                      ? balanceColor
                      : AppTheme.colors(context).textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
                mask: '¥****',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 迷你趋势图绘制器
class _MiniChartPainter extends CustomPainter {
  final List<double> data;
  final double minValue;
  final double range;
  final Color lineColor;

  _MiniChartPainter({
    required this.data,
    required this.minValue,
    required this.range,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final paint = Paint()
      ..color = lineColor.withValues(alpha: 0.6)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final stepX = size.width / (data.length - 1);

    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final normalizedY = (data[i] - minValue) / range;
      final y = size.height - (normalizedY * size.height);

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(path, paint);

    // 绘制最后一个点
    final lastX = (data.length - 1) * stepX;
    final lastNormalizedY = (data.last - minValue) / range;
    final lastY = size.height - (lastNormalizedY * size.height);

    final dotPaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(lastX, lastY), 2.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _MiniChartPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.minValue != minValue ||
        oldDelegate.range != range ||
        oldDelegate.lineColor != lineColor;
  }
}
