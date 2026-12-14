import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 横向快捷操作项数据模型
class HorizontalActionItem {
  final String title;
  final IconData icon;
  final Color color;
  final int? badge;
  final VoidCallback? onTap;

  const HorizontalActionItem({
    required this.title,
    required this.icon,
    required this.color,
    this.badge,
    this.onTap,
  });
}

/// 胶囊标签风格横向快捷操作组件
/// 与HeroSection的标签风格统一
class HorizontalQuickActions extends StatelessWidget {
  // 内容区达到该宽度时，四个胶囊可保持单行；更窄时固定排成两列。
  static const double _singleRowMinWidth = 520;
  static const double _actionSpacing = 10;

  final List<HorizontalActionItem> items;
  final Duration animationDelay;

  const HorizontalQuickActions({
    super.key,
    required this.items,
    this.animationDelay = Duration.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingM),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useCompactLayout = constraints.maxWidth < _singleRowMinWidth;
          final compactActionWidth =
              (constraints.maxWidth - _actionSpacing) / 2;

          return Wrap(
            spacing: _actionSpacing,
            runSpacing: _actionSpacing,
            alignment: WrapAlignment.center,
            children: items.map((item) {
              final button = _CapsuleActionButton(
                item: item,
                expanded: useCompactLayout,
              );

              return useCompactLayout
                  ? SizedBox(width: compactActionWidth, child: button)
                  : button;
            }).toList(),
          );
        },
      ),
    );
  }
}

/// 胶囊样式快捷操作按钮
class _CapsuleActionButton extends StatelessWidget {
  final HorizontalActionItem item;
  final bool expanded;

  const _CapsuleActionButton({
    required this.item,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final title = Text(
      item.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: TextStyle(
        color: item.color,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(item.icon, color: item.color, size: 16),
        const SizedBox(width: 6),
        if (expanded) Flexible(child: title) else title,
        if (item.badge != null && item.badge! > 0) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: item.color,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${item.badge}',
              style: TextStyle(
                color: ThemeData.estimateBrightnessForColor(item.color) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black87,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: item.color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: item.color.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: expanded ? Center(child: content) : content,
        ),
      ),
    );
  }
}
