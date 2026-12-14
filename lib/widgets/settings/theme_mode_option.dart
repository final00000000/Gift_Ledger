import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 互斥的外观选项；图标与选中标记分开布局，避免选中后重叠。
class ThemeModeOption extends StatelessWidget {
  const ThemeModeOption({
    super.key,
    required this.mode,
    required this.label,
    required this.icon,
    required this.selected,
    required this.vertical,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool selected;
  final bool vertical;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
          color: selected ? colors.primary : colors.border, width: 1.5),
    );
    return Semantics(
      key: ValueKey('theme-mode-${mode.name}'),
      label: label,
      button: true,
      selected: selected,
      enabled: onTap != null,
      inMutuallyExclusiveGroup: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: selected
              ? Color.alphaBlend(
                  colors.primary.withValues(alpha: 0.08), colors.surface)
              : colors.surfaceVariant,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            focusColor: colors.primary.withValues(alpha: 0.16),
            hoverColor: colors.primary.withValues(alpha: 0.06),
            child: vertical ? _buildListItem(context) : _buildTile(context),
          ),
        ),
      ),
    );
  }

  Widget _buildTile(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 88),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildIcon(context, 28),
                const SizedBox(height: 8),
                _buildLabel(context, TextAlign.center),
              ],
            ),
          ),
          Positioned(top: 8, right: 8, child: _buildSelection(context)),
        ],
      ),
    );
  }

  Widget _buildListItem(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            _buildIcon(context, 24),
            const SizedBox(width: 12),
            Expanded(child: _buildLabel(context, TextAlign.start)),
            const SizedBox(width: 12),
            _buildSelection(context),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(BuildContext context, double size) => Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Icon(
          icon,
          key: ValueKey('theme-mode-${mode.name}-icon'),
          size: size,
          color: selected
              ? AppTheme.colors(context).primary
              : AppTheme.colors(context).textSecondary,
        ),
      );

  Widget _buildLabel(BuildContext context, TextAlign alignment) => Text(
        label,
        textAlign: alignment,
        style: TextStyle(
          fontSize: 14,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: selected
              ? AppTheme.colors(context).primary
              : AppTheme.colors(context).textPrimary,
        ),
      );

  Widget _buildSelection(BuildContext context) => SizedBox(
        width: 20,
        height: 20,
        child: selected
            ? Icon(
                Icons.check_circle_rounded,
                key: ValueKey('theme-mode-${mode.name}-check'),
                size: 20,
                color: AppTheme.colors(context).primary,
              )
            : null,
      );
}
