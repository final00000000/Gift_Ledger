part of '../chart_widgets.dart';

/// 统计列表项 (背景进度条风格)
class StatListItem extends StatelessWidget {
  final String label;
  final double amount;
  final double totalAmount;
  final Color color;
  final IconData icon;

  const StatListItem({
    super.key,
    required this.label,
    required this.amount,
    required this.totalAmount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = totalAmount == 0 ? 0.0 : amount / totalAmount;
    final displayRatio = ratio.isNaN ? 0.0 : ratio;

    return Container(
      margin: const EdgeInsets.only(bottom: AppTheme.spacingL),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(20),
        // 极其轻微的底部阴影或边框
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.01),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          // 深度感图标容器
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color.withValues(alpha: 0.12),
                  color.withValues(alpha: 0.04),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    PrivacyAwareText(
                      label,
                      mask: '事由',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppTheme.colors(context).textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    PrivacyAwareText(
                      '¥${formatMoney(amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // 高级感丝绸进度条
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // 背景轨道
                      Container(
                        height: 12,
                        width: double.infinity,
                        color: AppTheme.colors(context).surfaceVariant,
                      ),
                      // 进度填充
                      TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 1500),
                        curve: Curves.easeOutQuart,
                        tween: Tween(begin: 0, end: displayRatio),
                        builder: (context, value, child) {
                          return FractionallySizedBox(
                            widthFactor: value,
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    color.withValues(alpha: 0.5),
                                    color,
                                    color.withValues(alpha: 0.8),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.3),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: value > 0.05
                                  ? Stack(
                                      children: [
                                        // 末端亮点 (Glowing Spot)
                                        Positioned(
                                          right: 2,
                                          top: 3,
                                          bottom: 3,
                                          child: Container(
                                            width: 6,
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.6),
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.8),
                                                  blurRadius: 4,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
