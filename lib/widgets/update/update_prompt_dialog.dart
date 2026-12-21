import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/update_target.dart';
import '../../services/update/update_controller.dart';
import '../../services/update/update_installer.dart';
import '../../theme/app_theme.dart';

part 'update_prompt_status_panel.dart';

enum UpdatePromptDialogAction {
  later,
  install,
}

class UpdatePromptDialogResult {
  final UpdatePromptDialogAction action;
  final bool ignoreCurrentVersion;

  const UpdatePromptDialogResult({
    required this.action,
    required this.ignoreCurrentVersion,
  });
}

class UpdatePromptDialog extends StatefulWidget {
  const UpdatePromptDialog({
    super.key,
    required this.target,
    this.onShown,
  });

  final UpdateTarget target;
  final VoidCallback? onShown;

  @override
  State<UpdatePromptDialog> createState() => _UpdatePromptDialogState();
}

class _UpdatePromptDialogState extends State<UpdatePromptDialog> {
  final ScrollController _notesScrollController = ScrollController();
  bool _ignoreCurrentVersion = false;
  bool _didNotifyShown = false;
  bool _didScheduleAutoClose = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _didNotifyShown) {
        return;
      }
      _didNotifyShown = true;
      widget.onShown?.call();
    });
  }

  @override
  void dispose() {
    _notesScrollController.dispose();
    super.dispose();
  }

  bool get _isBetaRelease {
    return widget.target.effectiveResolvedTargetChannel == UpdateChannel.beta;
  }

  String get _versionLabel {
    final version = widget.target.version;
    return version == null || version.isEmpty ? '版本信息不可用' : 'v$version';
  }

  String? _resolveErrorMessage(Object? error) {
    if (error is UpdateInstallerException) {
      return error.message;
    }
    return null;
  }

  String _buildNotesSummary(String notes) {
    final intro = <String>[];
    final highlights = <String>[];
    var hasSeenSection = false;
    var includeSection = false;

    String cleanLine(String line) {
      return line
          .replaceFirst(RegExp(r'^[-*]\s+'), '• ')
          .replaceAllMapped(RegExp(r'\*\*(.*?)\*\*'), (match) => match.group(1) ?? '')
          .replaceAll('`', '')
          .trim();
    }

    bool isReleaseMetadata(String line) {
      return RegExp(
        r'^\d{4}-\d{2}-\d{2}.*(?:发布|Build)',
        caseSensitive: false,
      ).hasMatch(line);
    }

    bool isPackageDetail(String line) {
      return RegExp(
        r'\.(?:apk|ipa|exe)\b|\b(?:apk|ipa|exe)\b|sha256:|下载地址',
        caseSensitive: false,
      ).hasMatch(line);
    }

    for (final rawLine in notes.replaceAll('\r\n', '\n').split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        continue;
      }

      if (line.startsWith('#')) {
        final heading = line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
        if (RegExp(r'^Release Notes|v\d+\.\d+\.\d+', caseSensitive: false)
            .hasMatch(heading)) {
          continue;
        }

        hasSeenSection = true;
        includeSection = RegExp(
          r'新增|优化|修复|更新内容|主要更新|功能改进',
        ).hasMatch(heading);
        // Section titles are only structural; keep the concise bullet points.
        continue;
      }

      if (isReleaseMetadata(line) || isPackageDetail(line)) {
        continue;
      }

      if (hasSeenSection) {
        if (includeSection) {
          highlights.add(cleanLine(line));
        }
      } else {
        intro.add(cleanLine(line));
      }
    }

    final lines = highlights.isNotEmpty ? highlights : intro;
    return lines.join('\n');
  }

  void _closeWithAction(UpdatePromptDialogAction action) {
    Navigator.of(context).pop(
      UpdatePromptDialogResult(
        action: action,
        ignoreCurrentVersion: _ignoreCurrentVersion,
      ),
    );
  }

  void _maybeAutoClose(UpdateState state) {
    if (_didScheduleAutoClose) {
      return;
    }

    if (state.target != null && state.status != UpdateStateStatus.upToDate) {
      return;
    }

    _didScheduleAutoClose = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final updateState = context.watch<UpdateController>().state;
    _maybeAutoClose(updateState);
    final mediaQuery = MediaQuery.of(context);
    final safeAvailableHeight = math.max(
      0.0,
      mediaQuery.size.height - mediaQuery.viewPadding.vertical - 48,
    );
    final maxDialogHeight = math.min(
      safeAvailableHeight,
      math.min(mediaQuery.size.height * 0.82, 580.0),
    );

    final effectiveTarget = updateState.target ?? widget.target;
    final errorMessage = _resolveErrorMessage(updateState.error);
    final notes = effectiveTarget.notes.trim().isEmpty
        ? '本次更新包含体验优化与问题修复。'
        : effectiveTarget.notes.trim();
    final progress = updateState.downloadProgress;
    final progressFraction = progress?.fraction;
    final percent = progressFraction == null
        ? null
        : (progressFraction * 100).clamp(0, 100).round();
    final isPermissionRequired =
        updateState.status == UpdateStateStatus.permissionRequired;
    final isDownloading = updateState.status == UpdateStateStatus.downloading;
    final isInstalling = updateState.status == UpdateStateStatus.installing;
    final showIgnoreOption =
        !isPermissionRequired && !isDownloading && !isInstalling;

    final primaryLabel = switch (updateState.status) {
      UpdateStateStatus.permissionRequired => '去授权',
      UpdateStateStatus.downloading =>
        percent == null ? '下载中…' : '下载中 $percent%',
      UpdateStateStatus.installing => '等待安装完成',
      UpdateStateStatus.error => '重新下载',
      _ => '立即更新',
    };

    final secondaryLabel = switch (updateState.status) {
      UpdateStateStatus.downloading => '后台继续',
      UpdateStateStatus.installing => '关闭',
      UpdateStateStatus.error => '关闭',
      _ => '稍后',
    };

    final statusPanel = _UpdateStatusPanel(
      isPermissionRequired: isPermissionRequired,
      isDownloading: isDownloading,
      isInstalling: isInstalling,
      errorMessage: errorMessage,
      progress: progress,
      percent: percent,
    );

    final ignoreCheckbox = CheckboxListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      contentPadding: EdgeInsets.zero,
      value: _ignoreCurrentVersion,
      controlAffinity: ListTileControlAffinity.leading,
      title: const Text(
        '这个版本不再提示',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      onChanged: (value) {
        setState(() {
          _ignoreCurrentVersion = value ?? false;
        });
      },
    );

    final actionRow = Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => _closeWithAction(
              UpdatePromptDialogAction.later,
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              side: BorderSide(
                color: AppTheme.colors(context).border,
              ),
              foregroundColor: AppTheme.colors(context).textPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: Text(secondaryLabel),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: isDownloading || isInstalling
                ? null
                : () {
                    context.read<UpdateController>().installCurrentTarget();
                  },
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              backgroundColor: AppTheme.colors(context).primary,
              disabledBackgroundColor:
                  AppTheme.colors(context).primary.withValues(alpha: 0.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            icon: Icon(
              isPermissionRequired
                  ? Icons.admin_panel_settings_outlined
                  : isDownloading
                      ? Icons.downloading_rounded
                      : Icons.download_rounded,
            ),
            label: Text(primaryLabel),
          ),
        ),
      ],
    );

    return PopScope(
      canPop: true,
      child: Dialog(
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: maxDialogHeight,
          ),
          child: Container(
            key: const ValueKey('update-prompt-dialog-card'),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            decoration: BoxDecoration(
              color: AppTheme.colors(context).surface,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color:
                      AppTheme.colors(context).shadow.withValues(alpha: 0.12),
                  blurRadius: 32,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxHeight >= 380) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 12),
                      statusPanel,
                      const SizedBox(height: 12),
                      Flexible(
                        child: _buildNotesCard(
                          notes: notes,
                          scrollable: true,
                        ),
                      ),
                      if (showIgnoreOption) ...[
                        const SizedBox(height: 2),
                        ignoreCheckbox,
                        const SizedBox(height: 4),
                      ] else
                        const SizedBox(height: 10),
                      actionRow,
                    ],
                  );
                }

                if (constraints.maxHeight >= 220) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 12),
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              statusPanel,
                              const SizedBox(height: 12),
                              _buildNotesCard(
                                notes: notes,
                                scrollable: false,
                              ),
                              if (showIgnoreOption) ...[
                                const SizedBox(height: 2),
                                ignoreCheckbox,
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      actionRow,
                    ],
                  );
                }

                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 12),
                      statusPanel,
                      const SizedBox(height: 12),
                      _buildNotesCard(
                        notes: notes,
                        scrollable: false,
                      ),
                      if (showIgnoreOption) ...[
                        const SizedBox(height: 2),
                        ignoreCheckbox,
                        const SizedBox(height: 4),
                      ] else
                        const SizedBox(height: 10),
                      actionRow,
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppTheme.colors(context).primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.colors(context).primary.withValues(alpha: 0.12),
            ),
          ),
          child: Icon(
            Icons.system_update_alt_rounded,
            color: AppTheme.colors(context).primary,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '发现新版本',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.colors(context).textPrimary,
                      ),
                    ),
                  ),
                  if (_isBetaRelease)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.colors(context)
                            .warning
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Beta',
                        style: TextStyle(
                          color: AppTheme.colors(context).warning,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _versionLabel,
                style: TextStyle(
                  color: AppTheme.colors(context).textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotesCard({
    required String notes,
    required bool scrollable,
  }) {
    final summary = _buildNotesSummary(notes);
    final displaySummary =
        summary.isEmpty ? '本次更新包含体验优化与问题修复。' : summary;
    final titleRow = Row(
      children: [
        Icon(
          Icons.article_outlined,
          size: 16,
          color: AppTheme.colors(context).textPrimary,
        ),
        const SizedBox(width: 6),
        Text(
          '更新说明',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppTheme.colors(context).textPrimary,
          ),
        ),
      ],
    );
    final notesText = Text(
      displaySummary,
      style: TextStyle(
        color: AppTheme.colors(context).textSecondary,
        fontSize: 13,
        height: 1.5,
      ),
    );

    return Container(
      key: const ValueKey('update-prompt-notes-card'),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14, 12, scrollable ? 8 : 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surfaceVariant,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.colors(context).border),
      ),
      child: scrollable
          ? LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxHeight < 60) {
                  return SingleChildScrollView(
                    key: const ValueKey('update-prompt-notes-scroll'),
                    controller: _notesScrollController,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleRow,
                        const SizedBox(height: 6),
                        notesText,
                      ],
                    ),
                  );
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: titleRow,
                    ),
                    const SizedBox(height: 6),
                    Flexible(
                      child: Scrollbar(
                        controller: _notesScrollController,
                        thumbVisibility: true,
                        radius: const Radius.circular(999),
                        thickness: 3,
                        child: SingleChildScrollView(
                          key: const ValueKey('update-prompt-notes-scroll'),
                          controller: _notesScrollController,
                          physics: const ClampingScrollPhysics(),
                          padding: const EdgeInsets.only(right: 6),
                          child: SizedBox(
                            width: double.infinity,
                            child: notesText,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleRow,
                const SizedBox(height: 6),
                notesText,
              ],
            ),
    );
  }
}
