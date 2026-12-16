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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '外观',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, constraints) {
            // 常见手机宽度保持三段横排；极窄屏或大字号时改为同一轨道内的纵向段。
            final stacked = constraints.maxWidth < 240 ||
                MediaQuery.textScalerOf(context).scale(14) > 19;
            return _buildTrack(context, controller, colors, stacked);
          }),
          const SizedBox(height: 10),
          Text(
            _descriptionFor(controller.mode),
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  String _descriptionFor(ThemeMode mode) => switch (mode) {
        ThemeMode.light => '始终使用浅色外观',
        ThemeMode.dark => '始终使用深色外观',
        ThemeMode.system => '跟随系统，自动切换浅色与深色',
      };

  Widget _buildTrack(
    BuildContext context,
    ThemeController controller,
    AppColors colors,
    bool stacked,
  ) {
    final options = _modes
        .map((entry) => ThemeModeOption(
              mode: entry.mode,
              label: entry.label,
              icon: entry.icon,
              selected: controller.mode == entry.mode,
              stacked: stacked,
              onTap: controller.isSaving
                  ? null
                  : () => _setMode(context, controller, entry.mode),
            ))
        .toList();
    return Container(
      key: const ValueKey('theme-mode-track'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < options.length; index++) ...[
                  if (index > 0) const SizedBox(height: 4),
                  options[index],
                ],
              ],
            )
          : Row(
              children: [
                for (var index = 0; index < options.length; index++) ...[
                  if (index > 0) const SizedBox(width: 4),
                  Expanded(child: options[index]),
                ],
              ],
            ),
    );
  }

  Future<void> _setMode(
    BuildContext context,
    ThemeController controller,
    ThemeMode mode,
  ) async {
    try {
      await controller.setMode(mode);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('主题设置保存失败，请重试')));
    }
  }
}
