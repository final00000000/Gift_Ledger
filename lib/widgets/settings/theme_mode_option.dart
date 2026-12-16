import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 主题模式分段选项：选中态通过整块填充表达，避免额外勾选图标造成拥挤。
class ThemeModeOption extends StatelessWidget {
  const ThemeModeOption({
    super.key,
    required this.mode,
    required this.label,
    required this.icon,
    required this.selected,
    required this.stacked,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool selected;
  final bool stacked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final enabled = onTap != null;
    final foreground = selected
        ? (enabled ? onPrimary : onPrimary.withValues(alpha: 0.72))
        : (enabled
            ? colors.textSecondary
            : colors.textSecondary.withValues(alpha: 0.5));

    return Semantics(
      key: ValueKey('theme-mode-${mode.name}'),
      label: label,
      button: true,
      selected: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          key: ValueKey('theme-mode-${mode.name}-surface'),
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: stacked
                ? _buildRow(context, foreground)
                : _buildTile(context, foreground),
          ),
        ),
      ),
    );
  }

  Widget _buildTile(BuildContext context, Color foreground) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildIcon(foreground, 22),
            const SizedBox(height: 6),
            _buildLabel(foreground, TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, Color foreground) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _buildIcon(foreground, 22),
            const SizedBox(width: 10),
            Expanded(child: _buildLabel(foreground, TextAlign.start)),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(Color color, double size) => Icon(
        icon,
        key: ValueKey('theme-mode-${mode.name}-icon'),
        size: size,
        color: color,
      );

  Widget _buildLabel(Color color, TextAlign alignment) => Text(
        label,
        textAlign: alignment,
        maxLines: stacked ? 2 : 1,
        overflow: stacked ? TextOverflow.visible : TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          height: 1.25,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      );
}
