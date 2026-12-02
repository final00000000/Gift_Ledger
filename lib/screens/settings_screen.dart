import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_toast.dart';
import '../widgets/export_dialogs.dart';
import '../services/template_service.dart';
import '../services/theme_preference.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/security_service.dart';
import '../services/update/app_build_info_service.dart';
import '../services/update/update_controller.dart';
import '../widgets/pin_code_dialog.dart';
import '../widgets/update/about_app_entry_tile.dart';
import 'about_app_screen.dart';
import 'template_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.storageService,
    this.templateService,
    this.notificationService,
    this.securityService,
    this.initialAppVersion,
  });

  final Object? storageService;
  final Object? templateService;
  final Object? notificationService;
  final Object? securityService;
  final String? initialAppVersion;

  @override
  State<SettingsScreen> createState() => SettingsScreenState();
}

class SettingsScreenState extends State<SettingsScreen> {
  bool _defaultIsReceived = true;
  bool _useFuzzyAmount = false;
  bool _notificationsEnabled = false;
  bool _statsIncludeEventBooks = true;
  bool _eventBooksEnabled = true;
  String _securityMode = SecurityService.modeNone;
  String _appVersion = '';
  late final dynamic _templateService;
  late final dynamic _notificationService;
  late final dynamic _db;
  late final dynamic _securityService;
  final AppBuildInfoService _appBuildInfoService = const AppBuildInfoService();

  @override
  void initState() {
    super.initState();
    _templateService = widget.templateService ?? TemplateService();
    _notificationService = widget.notificationService ?? NotificationService();
    _db = widget.storageService ?? StorageService();
    _securityService = widget.securityService ?? SecurityService();

    // 监听 StorageService 变化，自动刷新设置
    _db.addListener(_onDataChanged);
    if (widget.initialAppVersion != null) {
      _appVersion = widget.initialAppVersion!;
    } else {
      _loadAppInfo();
    }
    _loadSettings();
  }

  /// StorageService 数据变化时的回调
  void _onDataChanged() {
    if (mounted) {
      _loadSettings();
    }
  }

  Future<void> _loadAppInfo() async {
    try {
      final buildInfo = await _appBuildInfoService.getCurrentBuildInfo();
      if (!mounted) return;
      setState(() {
        _appVersion = buildInfo.version;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _appVersion = '';
      });
    }
  }

  @override
  void dispose() {
    _db.removeListener(_onDataChanged);
    super.dispose();
  }

  Future<void> _loadSettings() async {
    // 并行加载所有设置
    final Future<bool> defaultIsReceivedFuture = _db.getDefaultIsReceived();
    final Future<bool> useFuzzyAmountFuture =
        _templateService.getUseFuzzyAmount();
    final Future<bool> notificationsEnabledFuture =
        _notificationService.isEnabled();
    final Future<bool> statsIncludeEventBooksFuture =
        _db.getStatsIncludeEventBooks();
    final Future<bool> eventBooksEnabledFuture = _db.getEventBooksEnabled();
    final Future<String> securityModeFuture =
        _securityService.getSecurityMode();

    final results = await Future.wait<dynamic>([
      defaultIsReceivedFuture,
      useFuzzyAmountFuture,
      notificationsEnabledFuture,
      statsIncludeEventBooksFuture,
      eventBooksEnabledFuture,
      securityModeFuture,
    ]);

    if (mounted) {
      setState(() {
        _defaultIsReceived = results[0] as bool;
        _useFuzzyAmount = results[1] as bool;
        _notificationsEnabled = results[2] as bool;
        _statsIncludeEventBooks = results[3] as bool;
        _eventBooksEnabled = results[4] as bool;
        _securityMode = results[5] as String;
      });
    }
  }

  Future<void> _saveSetting(bool value) async {
    await _db.setDefaultIsReceived(value);
    setState(() {
      _defaultIsReceived = value;
    });
    if (mounted) {
      CustomToast.show(context, '设置已保存');
    }
  }

  Future<void> _handleSecurityModeChange(String mode) async {
    if (mode == _securityMode) return;

    // 关键修复：如果当前已经有锁（不是无锁模式），修改设置前必须验证密码
    // 无论是关闭锁、还是切换模式，都需要验证
    if (_securityMode != SecurityService.modeNone) {
      if (!mounted) return;
      // 弹出验证框
      final verified = await PinCodeDialog.show(context);
      if (!verified) return; // 验证失败，终止修改
    }

    // 如果要开启安全模式，必须先检查是否有密码
    if (mode != SecurityService.modeNone) {
      final hasPin = await _securityService.hasPin();
      if (!hasPin) {
        if (!mounted) return;
        final pinSet = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => PinCodeDialog(
            isSettingPin: true,
            onPinSet: (pin) => _securityService.setPin(pin),
          ),
        );

        if (pinSet != true) return; // 用户取消设置密码
      } else {
        // 如果已经有密码，且是从无锁切到有锁，这里不需要额外验证
        // (因为上面已经验证了从有锁切过来的情况；如果是无锁切有锁，只要有密码就行，或者强制验证一次也无妨，保持逻辑简单)
      }
    }

    await _securityService.setSecurityMode(mode);
    setState(() => _securityMode = mode);

    // 隐形模式下，自动关闭"显示首页金额"
    if (mode == SecurityService.modeInvisible) {
      // 更新数据库设置（逻辑上已经由SecurityService控制）
      await _db.setShowHomeAmounts(false);
    }
  }

  Future<void> _changePassword() async {
    // 先验证旧密码
    final currentContext = context;
    final verified = await PinCodeDialog.show(currentContext);
    if (!verified || !currentContext.mounted) return;

    await showModalBottomSheet(
      context: currentContext,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) => PinCodeDialog(
        isSettingPin: true,
        title: '设置新密码',
        onPinSet: (pin) async {
          await _securityService.setPin(pin);
          if (!dialogContext.mounted) return;
          CustomToast.show(dialogContext, '密码修改成功');
        },
      ),
    );
  }

  /// 公开刷新方法，供控制器调用
  void refreshData() {
    _loadSettings();
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.ledgerColors.paper,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // 简化的头部
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '设置',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => launchUrl(
                        Uri.parse(
                            'https://github.com/final00000000/Gift_Ledger'),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: FaIcon(FontAwesomeIcons.github,
                          size: 22, color: context.ledgerColors.ink),
                      style: IconButton.styleFrom(
                        foregroundColor: context.ledgerColors.muted,
                      ),
                      tooltip: 'GitHub',
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionCard(
                      title: '外观',
                      children: [
                        _buildNavigationTile(
                          icon: Icons.brightness_6_outlined,
                          iconColor: context.ledgerColors.gold,
                          title: '主题模式',
                          subtitle: context.watch<ThemePreference>().mode.label,
                          onTap: _showThemePicker,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 安全与隐私
                    _buildSectionCard(
                      title: '安全与隐私',
                      children: [
                        _buildNavigationTile(
                          icon: Icons.security_rounded,
                          iconColor: _securityMode == SecurityService.modeNone
                              ? context.ledgerColors.muted
                              : (_securityMode == SecurityService.modeInvisible
                                  ? context.ledgerColors.red
                                  : context.ledgerColors.orange),
                          title: '应用安全锁',
                          subtitle: _getSecurityModeText(_securityMode),
                          onTap: () => _showSecurityModePicker(),
                        ),
                        if (_securityMode != SecurityService.modeNone) ...[
                          const Divider(height: 1, indent: 52),
                          _buildNavigationTile(
                            icon: Icons.password_rounded,
                            iconColor: context.ledgerColors.ink,
                            title: '修改安全密码',
                            subtitle: '重置您的6位PIN码',
                            onTap: _changePassword,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 记账与统计
                    _buildSectionCard(
                      title: '记账与统计',
                      children: [
                        _buildSwitchTile(
                          icon: Icons.auto_awesome_rounded,
                          iconColor: context.ledgerColors.red,
                          title: '默认收礼模式',
                          subtitle: '新建记录时默认选中收礼',
                          value: _defaultIsReceived,
                          onChanged: (v) => _saveSetting(v),
                        ),
                        const Divider(height: 1, indent: 52),
                        _buildSwitchTile(
                          icon: Icons.pie_chart_rounded,
                          iconColor: context.ledgerColors.blue,
                          title: '统计包含活动簿',
                          subtitle: '首页统计是否包含活动簿内的礼金',
                          value: _statsIncludeEventBooks,
                          onChanged: (v) async {
                            await _db.setStatsIncludeEventBooks(v);
                            if (!context.mounted) return;
                            setState(() => _statsIncludeEventBooks = v);
                            CustomToast.show(context, '设置已保存');
                          },
                        ),
                        const Divider(height: 1, indent: 52),
                        _buildSwitchTile(
                          icon: Icons.book_outlined,
                          iconColor: context.ledgerColors.gold,
                          title: '启用活动簿',
                          subtitle: '关闭后首页不显示活动簿入口',
                          value: _eventBooksEnabled,
                          onChanged: (v) async {
                            await _db.setEventBooksEnabled(v);
                            if (!context.mounted) return;
                            setState(() => _eventBooksEnabled = v);
                            CustomToast.show(context, '设置已保存');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // 还礼提醒
                    _buildSectionCard(
                      title: '还礼提醒',
                      children: [
                        _buildSwitchTile(
                          icon: Icons.blur_on_rounded,
                          iconColor: context.ledgerColors.red,
                          title: '模糊金额',
                          subtitle: '提醒话术中将金额显示为"千把块"等',
                          value: _useFuzzyAmount,
                          onChanged: (v) async {
                            await _templateService.setUseFuzzyAmount(v);
                            if (!context.mounted) return;
                            setState(() => _useFuzzyAmount = v);
                            CustomToast.show(context, '设置已保存');
                          },
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildNavigationTile(
                          icon: Icons.chat_bubble_outline_rounded,
                          iconColor: context.ledgerColors.red,
                          title: '话术模板',
                          subtitle: '自定义提醒消息模板',
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TemplateSettingsScreen()),
                          ),
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildSwitchTile(
                          icon: Icons.notifications_active_rounded,
                          iconColor: context.ledgerColors.red,
                          title: '每月提醒',
                          subtitle: '每月初提醒待处理人情，不显示姓名和金额',
                          value: _notificationsEnabled,
                          onChanged: (v) async {
                            await _notificationService.setEnabled(v);
                            if (!context.mounted) return;
                            setState(() => _notificationsEnabled = v);
                            CustomToast.show(
                              context,
                              v ? '已开启每月提醒' : '已关闭每月提醒',
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 数据管理
                    _buildSectionCard(
                      title: '数据管理',
                      children: [
                        _buildNavigationTile(
                          icon: Icons.file_upload_outlined,
                          iconColor: context.ledgerColors.red,
                          title: '导出数据',
                          subtitle: '备份数据到本地或分享',
                          onTap: () => ExportDialogs.showExportOptions(context),
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildNavigationTile(
                          icon: Icons.file_download_outlined,
                          iconColor: context.ledgerColors.red,
                          title: '导入数据',
                          subtitle: '恢复备份或从 Excel 导入',
                          onTap: () =>
                              ExportDialogs.showImportOptions(context, () {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('数据导入成功，请下拉刷新首页查看')),
                              );
                            }
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // 关于
                    _buildSectionCard(
                      title: '关于',
                      children: [
                        Selector<UpdateController,
                            ({bool showRedDot, String? chipText})>(
                          selector: (_, controller) =>
                              _resolveAboutUpdateEntryState(controller.state),
                          builder: (context, aboutUpdateState, _) {
                            return AboutAppEntryTile(
                              currentVersion: _appVersion,
                              showRedDot: aboutUpdateState.showRedDot,
                              showUpdateChip: aboutUpdateState.chipText != null,
                              updateChipText:
                                  aboutUpdateState.chipText ?? '发现新版本',
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AboutAppScreen(
                                      currentVersion: _appVersion,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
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

  Future<void> _showThemePicker() async {
    final preference = context.read<ThemePreference>();
    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('主题模式',
                  style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            for (final mode in ThemeMode.values)
              ListTile(
                leading: Icon(switch (mode) {
                  ThemeMode.system => Icons.brightness_auto_outlined,
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                }),
                title: Text(mode.label),
                selected: mode == preference.mode,
                trailing: mode == preference.mode
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(sheetContext, mode),
              ),
          ],
        ),
      ),
    );
    if (selected != null) await preference.select(selected);
  }

  void _showSecurityModePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.ledgerColors.surface,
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
                    color: context.ledgerColors.line,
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
              color: context.ledgerColors.muted,
            ),
            _buildModeOption(
              mode: SecurityService.modeInvisible,
              title: '隐形防护 (推荐)',
              subtitle: '金额、姓名及备注默认隐藏，查看详情或编辑时验证',
              icon: Icons.visibility_off_rounded,
              color: context.ledgerColors.red,
            ),
            _buildModeOption(
              mode: SecurityService.modeFortress,
              title: '堡垒模式',
              subtitle: '每次打开应用或从后台切回时强制验证',
              icon: Icons.lock_rounded,
              color: context.ledgerColors.orange,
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
                          color:
                              isSelected ? color : context.ledgerColors.ink)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: TextStyle(
                          fontSize: 12, color: context.ledgerColors.muted)),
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
        border: Border.all(color: context.ledgerColors.line),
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
                color: context.ledgerColors.muted,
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
          style: TextStyle(fontSize: 11, color: context.ledgerColors.muted)),
      trailing: Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: context.ledgerColors.red,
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
          style: TextStyle(fontSize: 11, color: context.ledgerColors.muted)),
      trailing: Icon(Icons.chevron_right_rounded,
          color: context.ledgerColors.muted, size: 20),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      visualDensity: VisualDensity.compact,
    );
  }
}
