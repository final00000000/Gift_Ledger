import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import '../widgets/settings/theme_settings_section.dart';
import '../widgets/custom_toast.dart';
import '../widgets/export_dialogs.dart';
import '../services/template_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/security_service.dart';
import '../services/app_version_service.dart';
import '../services/update/update_controller.dart';
import '../widgets/pin_code_dialog.dart';
import '../widgets/update/about_app_entry_tile.dart';
import 'about_app_screen.dart';
import 'template_settings_screen.dart';

part '../widgets/settings/settings_screen_sections.dart';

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
  final AppVersionService _appVersionService = const AppVersionService();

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
      final version = await _appVersionService.getAppVersion();
      if (!mounted) return;
      setState(() {
        _appVersion = version;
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
    if (!mounted) return;
    setState(() {
      _defaultIsReceived = value;
    });
    CustomToast.show(context, '设置已保存');
  }

  Future<void> _handleSecurityModeChange(String mode) async {
    if (mode == _securityMode) return;

    // 关键修复：如果当前已经有锁（不是无锁模式），修改设置前必须验证密码
    // 无论是关闭锁、还是切换模式，都需要验证
    if (_securityMode != SecurityService.modeNone) {
      if (!mounted) return;
      // 弹出验证框
      final verified = await PinCodeDialog.show(context);
      if (!verified || !mounted) return; // 验证失败或页面已关闭时终止修改
    }

    // 如果要开启安全模式，必须先检查是否有密码
    if (mode != SecurityService.modeNone) {
      final hasPin = await _securityService.hasPin();
      if (!mounted) return;
      if (!hasPin) {
        final pinSet = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => PinCodeDialog(
            isSettingPin: true,
            onPinSet: (pin) => _securityService.setPin(pin),
          ),
        );

        if (pinSet != true || !mounted) return; // 用户取消或页面已关闭
      } else {
        // 如果已经有密码，且是从无锁切到有锁，这里不需要额外验证
        // (因为上面已经验证了从有锁切过来的情况；如果是无锁切有锁，只要有密码就行，或者强制验证一次也无妨，保持逻辑简单)
      }
    }

    await _securityService.setSecurityMode(mode);
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.colors(context).background,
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
                          size: 22,
                          color: AppTheme.colors(context).textPrimary),
                      style: IconButton.styleFrom(
                        foregroundColor: AppTheme.colors(context).textSecondary,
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
                    const ThemeSettingsSection(),
                    const SizedBox(height: 16),
                    // 安全与隐私
                    _buildSectionCard(
                      title: '安全与隐私',
                      children: [
                        _buildNavigationTile(
                          icon: Icons.security_rounded,
                          iconColor: _securityMode == SecurityService.modeNone
                              ? AppTheme.colors(context).textSecondary
                              : (_securityMode == SecurityService.modeInvisible
                                  ? AppTheme.colors(context).primary
                                  : AppTheme.colors(context).warning),
                          title: '应用安全锁',
                          subtitle: _getSecurityModeText(_securityMode),
                          onTap: () => _showSecurityModePicker(),
                        ),
                        if (_securityMode != SecurityService.modeNone) ...[
                          const Divider(height: 1, indent: 52),
                          _buildNavigationTile(
                            icon: Icons.password_rounded,
                            iconColor: AppTheme.colors(context).textPrimary,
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
                          iconColor: AppTheme.colors(context).primary,
                          title: '默认收礼模式',
                          subtitle: '新建记录时默认选中收礼',
                          value: _defaultIsReceived,
                          onChanged: (v) => _saveSetting(v),
                        ),
                        const Divider(height: 1, indent: 52),
                        _buildSwitchTile(
                          icon: Icons.pie_chart_rounded,
                          iconColor: Theme.of(context).colorScheme.tertiary,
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
                          iconColor: Theme.of(context).colorScheme.tertiary,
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
                          iconColor: AppTheme.colors(context).primary,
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
                          iconColor: AppTheme.colors(context).primary,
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
                          iconColor: AppTheme.colors(context).primary,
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
                          iconColor: AppTheme.colors(context).primary,
                          title: '导出数据',
                          subtitle: '备份数据到本地或分享',
                          onTap: () => ExportDialogs.showExportOptions(context),
                        ),
                        const Divider(height: 1, indent: 56),
                        _buildNavigationTile(
                          icon: Icons.file_download_outlined,
                          iconColor: AppTheme.colors(context).primary,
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
}
