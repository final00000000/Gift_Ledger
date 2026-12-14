part of '../../screens/settings_screen.dart';

// 页面展示辅助逻辑独立存放，安全设置行为仍由页面状态管理。
extension _SettingsScreenSections on SettingsScreenState {
  ({bool showRedDot, String? chipText}) _resolveAboutUpdateEntryState(
    UpdateState updateState,
  ) {
    final shouldShowUpdateState = updateState.showRedDot ||
        updateState.target != null ||
        updateState.status == UpdateStateStatus.downloading ||
        updateState.status == UpdateStateStatus.installing ||
        updateState.status == UpdateStateStatus.permissionRequired;

    if (!shouldShowUpdateState) {
      return (showRedDot: false, chipText: null);
    }

    final defaultChipText = switch (updateState.status) {
      UpdateStateStatus.downloading => '后台下载中',
      UpdateStateStatus.installing => '等待安装',
      UpdateStateStatus.permissionRequired => '需开启权限',
      UpdateStateStatus.error => '更新未完成',
      _ => '发现新版本',
    };

    switch (updateState.status) {
      case UpdateStateStatus.downloading:
        final fraction = updateState.downloadProgress?.fraction;
        if (fraction == null) {
          return (showRedDot: true, chipText: defaultChipText);
        }
        final percent = (fraction * 100).clamp(0, 100).round();
        return (showRedDot: true, chipText: '下载中 $percent%');
      case UpdateStateStatus.installing:
        return (showRedDot: true, chipText: defaultChipText);
      case UpdateStateStatus.permissionRequired:
        return (showRedDot: true, chipText: defaultChipText);
      case UpdateStateStatus.error:
        return (
          showRedDot: updateState.target != null || updateState.showRedDot,
          chipText: updateState.target == null ? null : defaultChipText,
        );
      case UpdateStateStatus.available:
      case UpdateStateStatus.idle:
      case UpdateStateStatus.checking:
      case UpdateStateStatus.upToDate:
      case UpdateStateStatus.unsupported:
        return (showRedDot: true, chipText: '发现新版本');
    }
  }

  String _getSecurityModeText(String mode) {
    switch (mode) {
      case SecurityService.modeInvisible:
        return '隐形防护 (推荐): 隐藏金额和姓名';
      case SecurityService.modeFortress:
        return '堡垒模式: 启动时锁定';
      default:
        return '已关闭';
    }
  }

  void _showSecurityModePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppTheme.colors(context).border,
                    borderRadius: BorderRadius.circular(2))),
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('选择安全模式',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
            _buildModeOption(
              mode: SecurityService.modeNone,
              title: '关闭 (无锁)',
              subtitle: '进入应用无需密码，金额和姓名直接显示',
              icon: Icons.lock_open_rounded,
              color: AppTheme.colors(context).textSecondary,
            ),
            _buildModeOption(
              mode: SecurityService.modeInvisible,
              title: '隐形防护 (推荐)',
              subtitle: '金额、姓名及备注默认隐藏，查看详情或编辑时验证',
              icon: Icons.visibility_off_rounded,
              color: AppTheme.colors(context).primary,
            ),
            _buildModeOption(
              mode: SecurityService.modeFortress,
              title: '堡垒模式',
              subtitle: '每次打开应用或从后台切回时强制验证',
              icon: Icons.lock_rounded,
              color: AppTheme.colors(context).warning,
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildModeOption({
    required String mode,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _securityMode == mode;
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        _handleSecurityModeChange(mode);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        color: isSelected ? color.withValues(alpha: 0.05) : null,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? color
                              : AppTheme.colors(context).textPrimary)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.colors(context).textSecondary)),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle_rounded, color: color),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(
      {required String title, required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.colors(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.colors(context).textSecondary,
              ),
            ),
          ),
          ...children,
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 11, color: AppTheme.colors(context).textSecondary)),
      trailing: Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: AppTheme.colors(context).primary,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildNavigationTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor, size: 18),
      ),
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 11, color: AppTheme.colors(context).textSecondary)),
      trailing: Icon(Icons.chevron_right_rounded,
          color: AppTheme.colors(context).textSecondary, size: 20),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      visualDensity: VisualDensity.compact,
    );
  }
}
