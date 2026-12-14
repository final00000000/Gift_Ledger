import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/update_target.dart';
import '../services/update/update_controller.dart';
import '../services/update/app_build_info_service.dart';
import '../services/update/update_prompt_policy.dart';
import '../services/update/update_ui_coordinator.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_toast.dart';
import '../widgets/update/update_channel_section.dart';
import '../widgets/update/update_release_notes_section.dart';
import '../widgets/update/update_settings_section.dart';

class AboutAppScreen extends StatefulWidget {
  const AboutAppScreen({
    super.key,
    required this.currentVersion,
  });

  final String currentVersion;

  @override
  State<AboutAppScreen> createState() => _AboutAppScreenState();
}

class _AboutAppScreenState extends State<AboutAppScreen> {
  static final Uri _githubUri =
      Uri.parse('https://github.com/final00000000/Gift_Ledger');

  String get _versionLabel {
    return widget.currentVersion.trim().isEmpty
        ? '当前版本未知'
        : '当前版本 v${widget.currentVersion}';
  }

  Future<void> _handleManualUpdateCheck(UpdateController controller) async {
    await controller.checkForUpdates(source: UpdateCheckSource.manual);
    final state = controller.state;

    if (state.status == UpdateStateStatus.unsupported) {
      if (mounted) {
        CustomToast.show(context, '当前平台不支持应用内检查更新，请前往 GitHub 查看发布');
      }
      return;
    }

    if (state.status == UpdateStateStatus.error) {
      if (mounted) {
        CustomToast.show(context, '当前网络不可用，或暂时无法访问更新服务');
      }
      return;
    }

    if (state.target != null) {
      scheduleManualUpdatePresentation(
        controller: controller,
        target: state.target!,
        isMounted: () => mounted,
        schedulePostFrame: WidgetsBinding.instance.addPostFrameCallback,
        showMessage: (message) {
          CustomToast.show(context, message);
        },
      );
      return;
    }

    if (!mounted) {
      return;
    }

    if (state.status == UpdateStateStatus.upToDate) {
      CustomToast.show(context, '当前已是最新版本');
    }
  }

  Future<void> _handleInstallCurrentUpdate(UpdateController controller) async {
    final message = await installCurrentUpdateAndCollectMessage(controller);
    if (!mounted || message == null || message.isEmpty) {
      return;
    }

    CustomToast.show(context, message);
  }

  void _handleUpdateChannelChanged(UpdateController controller, bool enabled) {
    controller.setSelectedChannel(
      enabled ? UpdateChannel.beta : UpdateChannel.stable,
    );
    if (!mounted) {
      return;
    }

    CustomToast.show(context, enabled ? '已切换到 Beta 通道' : '已切换到稳定通道');
  }

  Future<void> _openGithub() async {
    await launchUrl(
      _githubUri,
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isIos = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final supportsUpdates = AppBuildInfoService.supportsInAppUpdates;
    final updateController = context.watch<UpdateController>();
    final updateState = updateController.state;
    final updateTarget = updateState.target;
    final updateBusy = updateState.status == UpdateStateStatus.checking ||
        updateState.status == UpdateStateStatus.permissionRequired ||
        updateState.status == UpdateStateStatus.downloading ||
        updateState.status == UpdateStateStatus.installing;

    return Scaffold(
      backgroundColor: AppTheme.colors(context).background,
      appBar: AppBar(
        title: const Text('关于随礼记'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _AboutHeader(versionLabel: _versionLabel),
          const SizedBox(height: 16),
          if (!supportsUpdates)
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.colors(context).border),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isIos ? 'iOS 版本说明' : '版本说明',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.colors(context).textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isIos
                        ? '当前 iOS 版本不支持应用内检查更新。你可以前往 GitHub 查看最新发布，并下载未签名 IPA 后自行签名安装。'
                        : kIsWeb
                            ? '网页版随站点部署更新，刷新页面即可加载已发布版本。其他平台安装包可前往 GitHub 查看。'
                            : '当前平台暂不支持应用内安装更新，请前往 GitHub 查看发布与安装说明。',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _openGithub,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('前往 GitHub 查看发布'),
                  ),
                ],
              ),
            )
          else
            UpdateSettingsSection(
              currentVersion: widget.currentVersion,
              status: updateState.status,
              lastSource: updateState.lastSource,
              target: updateTarget,
              onCheckPressed: () => _handleManualUpdateCheck(updateController),
              onInstallPressed: () =>
                  _handleInstallCurrentUpdate(updateController),
              error: updateState.error,
              installResult: updateState.installResult,
              downloadProgress: updateState.downloadProgress,
            ),
          if (supportsUpdates) ...[
            const SizedBox(height: 12),
            UpdateChannelSection(
              selectedChannel: updateController.selectedChannel,
              enabled: !updateBusy,
              onBetaChanged: (enabled) {
                _handleUpdateChannelChanged(updateController, enabled);
              },
            ),
          ],
          if (supportsUpdates &&
              (updateTarget?.notes.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 12),
            UpdateReleaseNotesSection(notes: updateTarget!.notes),
          ],
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.colors(context).border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: FaIcon(
                    FontAwesomeIcons.github,
                    size: 18,
                    color: AppTheme.colors(context).textPrimary,
                  ),
                  title: const Text(
                    'GitHub',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '查看项目仓库与发布说明',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: AppTheme.colors(context).textSecondary,
                  ),
                  onTap: _openGithub,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                const Divider(height: 1, indent: 52),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context)
                          .primary
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppTheme.colors(context).primary,
                    ),
                  ),
                  title: const Text(
                    '版本信息',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _versionLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutHeader extends StatelessWidget {
  const _AboutHeader({
    required this.versionLabel,
  });

  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.colors(context).border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.colors(context).primary.withValues(alpha: 0.14),
                  AppTheme.colors(context).primary.withValues(alpha: 0.06),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.card_giftcard_rounded,
              color: AppTheme.colors(context).primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '随礼记',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.colors(context).textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  versionLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.colors(context).textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
