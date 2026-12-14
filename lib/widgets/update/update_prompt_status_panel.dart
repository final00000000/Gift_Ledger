part of 'update_prompt_dialog.dart';

/// 更新流程中的状态展示，颜色来自当前主题。
class _UpdateStatusPanel extends StatelessWidget {
  const _UpdateStatusPanel({
    required this.isPermissionRequired,
    required this.isDownloading,
    required this.isInstalling,
    required this.errorMessage,
    required this.progress,
    required this.percent,
  });

  final bool isPermissionRequired;
  final bool isDownloading;
  final bool isInstalling;
  final String? errorMessage;
  final DownloadProgress? progress;
  final int? percent;

  String _formatBytes(int bytes) {
    if (bytes <= 0) {
      return '0 B';
    }

    const units = <String>['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unitIndex = 0;
    while (value >= 1024 && unitIndex < units.length - 1) {
      value /= 1024;
      unitIndex += 1;
    }

    final digits = unitIndex == 0 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${units[unitIndex]}';
  }

  @override
  Widget build(BuildContext context) {
    if (isPermissionRequired) {
      return _UpdateStatusCard(
        icon: Icons.verified_user_outlined,
        accentColor: AppTheme.colors(context).primary,
        title: '需要先开启安装权限',
        description: errorMessage ?? '完成授权后返回应用，会自动继续这次更新。',
        footer: Text(
          '点击“去授权”后按系统提示开启权限，再返回随礼记继续更新。',
          style: TextStyle(
            color: AppTheme.colors(context).textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      );
    }

    if (isDownloading) {
      final currentProgress = progress;
      final progressText = currentProgress == null
          ? '正在准备下载，请保持网络畅通'
          : currentProgress.hasTotalBytes
              ? '${_formatBytes(currentProgress.receivedBytes)} / ${_formatBytes(currentProgress.totalBytes)}'
              : '已下载 ${_formatBytes(currentProgress.receivedBytes)}';
      return _UpdateStatusCard(
        icon: Icons.downloading_rounded,
        accentColor: AppTheme.colors(context).primary,
        title: percent == null ? '正在下载更新' : '正在下载更新 $percent%',
        description: '下载已开始，无需重复点击。关闭弹窗后也会继续下载。',
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    progressText,
                    style: TextStyle(
                      color: AppTheme.colors(context).textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (percent != null)
                  Text(
                    '$percent%',
                    style: TextStyle(
                      color: AppTheme.colors(context).primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress?.fraction,
                minHeight: 8,
                backgroundColor:
                    AppTheme.colors(context).primary.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppTheme.colors(context).primary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '可先关闭弹窗，稍后在设置 → 关于随礼记中查看进度。',
              style: TextStyle(
                color: AppTheme.colors(context).textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
    }

    if (isInstalling) {
      return _UpdateStatusCard(
        icon: Icons.install_mobile_rounded,
        accentColor: AppTheme.colors(context).primary,
        title: '准备安装更新',
        description: '下载已完成，请按系统提示继续安装。',
        footer: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.colors(context).primary.withValues(alpha: 0.82),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '若安装页未立即出现，可稍候片刻或回到应用继续。',
                style: TextStyle(
                  color: AppTheme.colors(context).textSecondary,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final currentError = errorMessage;
    if (currentError != null && currentError.isNotEmpty) {
      return _UpdateStatusCard(
        icon: Icons.error_outline_rounded,
        accentColor: AppTheme.colors(context).error,
        title: '本次更新未完成',
        description: currentError,
        footer: Text(
          '你可以稍后重试，下载会重新开始。',
          style: TextStyle(
            color: AppTheme.colors(context).textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      );
    }

    return _UpdateStatusCard(
      icon: Icons.auto_awesome_rounded,
      accentColor: AppTheme.colors(context).primary,
      title: '建议现在更新',
      description: '点击“立即更新”后会在这里显示下载进度，下载完成后自动拉起安装。',
    );
  }
}

class _UpdateStatusCard extends StatelessWidget {
  const _UpdateStatusCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
    this.footer,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String description;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: TextStyle(
              color: AppTheme.colors(context).textSecondary,
              fontSize: 13,
              height: 1.55,
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}
