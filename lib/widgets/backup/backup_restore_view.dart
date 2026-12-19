import 'package:flutter/material.dart';

import '../../services/backup/backup_plan.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';
import 'backup_restore_sections.dart';

/// 三步恢复向导；只呈现状态，不持有或修改账本数据。
class BackupRestoreView extends StatelessWidget {
  const BackupRestoreView({
    super.key,
    required this.plan,
    required this.phase,
    required this.error,
    required this.complete,
    required this.acknowledged,
    required this.repairedAttachments,
    required this.scrollController,
    required this.onPick,
    required this.onApply,
    required this.onFinish,
    required this.onAcknowledged,
    this.onPreview,
    this.byteCount,
  });

  final BackupPlan? plan;
  final String? phase;
  final String? error;
  final bool complete;
  final bool acknowledged;
  final int repairedAttachments;
  final int? byteCount;
  final ScrollController scrollController;
  final VoidCallback onPick;
  final VoidCallback onApply;
  final VoidCallback onFinish;
  final ValueChanged<bool> onAcknowledged;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: LedgerColors.of(context).paper,
        appBar: AppBar(
          title: const Text('恢复礼簿'),
          backgroundColor: LedgerColors.of(context).paper,
          scrolledUnderElevation: 0,
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                LedgerStepRail(
                  labels: const ['选择备份', '核对内容', '完成'],
                  current:
                      complete ? 2 : (plan != null || phase != null ? 1 : 0),
                ),
                const SizedBox(height: 24),
                Text(
                    complete
                        ? '已归入礼簿'
                        : plan != null || phase != null
                            ? '核对恢复内容'
                            : '从备份找回往来',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: LedgerColors.of(context).ink)),
                const SizedBox(height: 8),
                Text(complete ? '本次恢复已结束，可以返回查看。' : '预览新增内容，确认后恢复。',
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: LedgerColors.of(context).muted)),
                const SizedBox(height: 24),
                if (phase != null) _progress(context),
                if (error != null)
                  LedgerNoticeBanner(
                      message: error!, tone: LedgerNoticeTone.error),
                if (complete) ...[
                  BackupCompletedPanel(
                      newGifts: plan?.newGifts ?? 0,
                      repaired: repairedAttachments),
                  if (plan?.missingAttachmentIds.isNotEmpty ?? false) ...[
                    const SizedBox(height: 16),
                    LedgerNoticeBanner(
                      message:
                          '仍有 ${plan!.missingAttachmentIds.length} 张旧凭证无法补足。缺失清单已保存在恢复前快照中。',
                      tone: LedgerNoticeTone.warning,
                    ),
                  ],
                ] else if (plan != null)
                  ..._previewContent(context, plan!)
                else if (phase == null) ...[
                  const BackupSelectionPanel(),
                  const SizedBox(height: 20),
                  const BackupProtectionNote(),
                ],
                if (error != null && onPreview != null && !complete)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: phase == null ? onPreview : null,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('重新预检'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: LedgerBottomBar(child: _primaryAction()),
      );

  Widget _progress(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Semantics(
          liveRegion: true,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: const LinearProgressIndicator(minHeight: 3)),
            const SizedBox(height: 10),
            Text(phase!,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: LedgerColors.of(context).muted)),
          ]),
        ),
      );

  List<Widget> _previewContent(BuildContext context, BackupPlan value) => [
        _fileContext(value),
        const SizedBox(height: 20),
        if (value.sourceFormatVersion != null) ...[
          LedgerNoticeBanner(
            message:
                '已识别 JSON 备份格式 ${value.sourceFormatVersion}。恢复会校验后追加合并，不会修改原备份文件。',
            tone: LedgerNoticeTone.info,
          ),
          const SizedBox(height: 16),
        ],
        if (value.legacyIdentityCount > 0) ...[
          LedgerNoticeBanner(
            message:
                '${value.legacyIdentityCount} 条旧记录缺少持久身份标识，恢复时会自动补齐；原备份文件保持不变。',
            tone: LedgerNoticeTone.warning,
          ),
          const SizedBox(height: 16),
        ],
        BackupPreviewSummary(plan: value),
        const SizedBox(height: 20),
        if (value.errors.isNotEmpty) ...[
          LedgerNoticeBanner(
              message: '发现 ${value.errors.length} 项问题，本次无法恢复',
              tone: LedgerNoticeTone.error),
          ...value.errors.take(20).map((message) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: PrivacyAwareText(message,
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: LedgerColors.of(context).red)))),
          if (value.errors.length > 20)
            Text('其余问题请修正备份文件后重新检查',
                style: TextStyle(
                    fontSize: 14, color: LedgerColors.of(context).muted)),
          const SizedBox(height: 12),
        ],
        if (value.missingAttachmentIds.isNotEmpty)
          LedgerNoticeBanner(
            message:
                '本机仍有 ${value.missingAttachmentIds.length} 张凭证缺失，本次备份无法补足。恢复前快照会记录缺失清单，不会标为完整备份。',
            tone: LedgerNoticeTone.warning,
          ),
        if (value.possibleDuplicates > 0) ...[
          LedgerNoticeBanner(
            message:
                '${value.possibleDuplicates} 位新身份与本机联系人同名。请先核对；系统不会按姓名自动合并。',
            tone: LedgerNoticeTone.warning,
          ),
          LedgerSurface(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _sameNames(context, value)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: acknowledged,
            onChanged: phase != null
                ? null
                : (selected) => onAcknowledged(selected ?? false),
            title: Text('已核对，保留为不同联系人',
                style: TextStyle(
                    fontSize: 14, color: LedgerColors.of(context).ink)),
            subtitle: Text('若确为同一人，恢复后可在联系人详情人工合并。',
                style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: LedgerColors.of(context).muted)),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 12),
        ],
        const BackupProtectionNote(),
      ];

  Widget _fileContext(BackupPlan value) => LayoutBuilder(
        builder: (context, constraints) {
          final summary = BackupFileSummary(
              exportDate: value.exportDate, byteCount: byteCount);
          final replaceButton = TextButton(
            onPressed: phase == null ? onPick : null,
            style: TextButton.styleFrom(
                foregroundColor: LedgerColors.of(context).muted,
                minimumSize: const Size(48, 48)),
            child: const Text('更换文件'),
          );
          final stacked = constraints.maxWidth < 340 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                summary,
                const SizedBox(height: 4),
                Align(alignment: Alignment.centerRight, child: replaceButton),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: summary),
              const SizedBox(width: 8),
              replaceButton,
            ],
          );
        },
      );

  Widget _sameNames(BuildContext context, BackupPlan value) {
    final existing = (value.currentSnapshot['guests'] as List).cast<Map>();
    final existingIds = existing.map((guest) => guest['stableId']).toSet();
    final names = existing.map((guest) => guest['name']).toSet();
    final added = (value.mergedSnapshot['guests'] as List)
        .cast<Map>()
        .where((guest) =>
            !existingIds.contains(guest['stableId']) &&
            names.contains(guest['name']))
        .toList();
    return SizedBox(
      height: 220,
      child: ListView.builder(
        itemCount: added.length,
        itemBuilder: (context, index) {
          final guest = added[index];
          return ListTile(
            leading: Icon(Icons.person_outline_rounded,
                color: LedgerColors.of(context).muted),
            title: PrivacyAwareText(guest['name'] as String, mask: '联系人'),
            subtitle: PrivacyAwareText(
                '${guest['relationship']} · ${guest['note'] ?? '无区别备注'}',
                mask: '身份信息已隐藏',
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
          );
        },
      ),
    );
  }

  Widget _primaryAction() {
    if (complete) {
      return FilledButton(onPressed: onFinish, child: const Text('完成，返回礼簿'));
    }
    final value = plan;
    if (value == null) {
      return FilledButton.icon(
        onPressed: phase == null ? onPick : null,
        icon: Icon(phase == null
            ? Icons.file_open_outlined
            : Icons.hourglass_top_rounded),
        label: Text(phase == null ? '选择备份文件' : '正在预检，请稍候'),
      );
    }
    return FilledButton(
      key: const ValueKey('backup-apply'),
      onPressed: phase == null &&
              value.canApply &&
              (value.possibleDuplicates == 0 || acknowledged)
          ? onApply
          : null,
      child: Text(phase != null
          ? '正在恢复，请稍候'
          : value.hasChanges
              ? value.newGifts == 0 && value.repairableAttachmentIds.isNotEmpty
                  ? '确认修复 ${value.repairableAttachmentIds.length} 张凭证'
                  : '确认恢复 ${value.newGifts} 笔往来'
              : '已全部存在，无需重复恢复'),
    );
  }
}
