import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../theme/app_theme.dart';
import '../../theme/theme_controller.dart';
import 'theme_mode_option.dart';

class ThemeSettingsSection extends StatelessWidget {
  const ThemeSettingsSection({super.key});

  static const _modes = [
    (mode: ThemeMode.system, label: '跟随系统', icon: Icons.brightness_6_rounded),
    (mode: ThemeMode.light, label: '浅色', icon: Icons.light_mode_rounded),
    (mode: ThemeMode.dark, label: '深色', icon: Icons.dark_mode_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController?>();
    if (controller == null) return const SizedBox.shrink();
    final colors = AppTheme.colors(context);
    return Container(
      key: const ValueKey('theme-settings-section'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeading(context),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, constraints) {
            // 窄屏或大字号改为列表，保留完整标签和足够的点击区域。
            final vertical = constraints.maxWidth <= 320 ||
                MediaQuery.textScalerOf(context).scale(14) >= 21;
            return _buildOptions(context, controller, vertical);
          }),
        ],
      ),
    );
  }

  Widget _buildHeading(BuildContext context) {
    final colors = AppTheme.colors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('外观',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary)),
        const SizedBox(height: 12),
        Text('主题模式',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary)),
        const SizedBox(height: 6),
        Text('跟随系统，自动切换浅色与深色',
            style: TextStyle(fontSize: 13, color: colors.textSecondary)),
      ],
    );
  }

  Widget _buildOptions(
      BuildContext context, ThemeController controller, bool vertical) {
    final options = _modes.map((entry) {
      return ThemeModeOption(
        mode: entry.mode,
        label: entry.label,
        icon: entry.icon,
        selected: controller.mode == entry.mode,
        vertical: vertical,
        onTap: controller.isSaving
            ? null
            : () => _setMode(context, controller, entry.mode),
      );
    }).toList();
    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < options.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            options[index],
          ],
        ],
      );
    }
    return Row(
      children: [
        for (var index = 0; index < options.length; index++) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(child: options[index]),
        ],
      ],
    );
  }

  Future<void> _setMode(
      BuildContext context, ThemeController controller, ThemeMode mode) async {
    try {
      await controller.setMode(mode);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('主题设置保存失败，请重试')));
    }
  }
}
