part of '../timeline_list_item.dart';

/// 时间轴日期分组头部
class TimelineDateHeader extends StatelessWidget {
  final DateTime date;

  const TimelineDateHeader({
    super.key,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy年MM月dd日');

    return Padding(
      padding: const EdgeInsets.only(
        left: 60,
        right: AppTheme.spacingM,
        top: AppTheme.spacingM,
        bottom: AppTheme.spacingS,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppTheme.colors(context).primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 14,
                  color: AppTheme.colors(context).primary,
                ),
                const SizedBox(width: 6),
                Text(
                  dateFormat.format(date),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.colors(context).primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            LunarUtils.getLunarDateString(date),
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.colors(context).textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
