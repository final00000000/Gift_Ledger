import 'package:flutter/material.dart';

import '../../services/backup/backup_plan.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

/// 恢复向导的只读展示区，预检和写入仍由页面原有状态流管理。
class BackupSelectionPanel extends StatelessWidget {
  const BackupSelectionPanel({super.key});

  @override
  Widget build(BuildContext context) => LedgerSurface(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(children: [
          Container(
            width: 80,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: LedgerColors.paper,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: LedgerColors.line),
            ),
            child: const Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.description_outlined,
                  size: 32, color: LedgerColors.red),
              SizedBox(height: 8),
              Text('JSON',
                  style: TextStyle(
                      color: LedgerColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5)),
            ]),
          ),
          const SizedBox(height: 20),
          const Text('选择随礼记 JSON 备份',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  color: LedgerColors.ink,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('找回旧时往来，先看看文件里有什么。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14, height: 1.5, color: LedgerColors.muted)),
          const SizedBox(height: 20),
          const Divider(height: 1, color: LedgerColors.line),
          const SizedBox(height: 16),
          const Text('支持备份 2.0 / 3 · 文件不超过 32 MB\n完整备份中的凭证总量不超过 20 MB',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, height: 1.6, color: LedgerColors.muted)),
        ]),
      );
}

class BackupFileSummary extends StatelessWidget {
  const BackupFileSummary({super.key, this.exportDate, this.byteCount});
  final String? exportDate;
  final int? byteCount;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(exportDate ?? '');
    final parts = <String>[
      if (date != null)
        '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')} 导出',
      if ((byteCount ?? 0) > 0)
        byteCount! >= 1024 * 1024
            ? '${(byteCount! / (1024 * 1024)).toStringAsFixed(1)} MB'
            : '${(byteCount! / 1024).toStringAsFixed(1)} KB',
    ];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: LedgerColors.inset,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.description_outlined,
            size: 22, color: LedgerColors.muted),
      ),
      const SizedBox(width: 12),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('已读取的备份',
            style: TextStyle(
                fontSize: 15,
                color: LedgerColors.ink,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(parts.isEmpty ? 'JSON 礼簿数据' : parts.join(' · '),
            style: const TextStyle(
                fontSize: 13, height: 1.5, color: LedgerColors.muted)),
      ])),
    ]);
  }
}

class BackupPreviewSummary extends StatelessWidget {
  const BackupPreviewSummary({super.key, required this.plan});
  final BackupPlan plan;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Expanded(
                child: Text('新增往来',
                    style: TextStyle(fontSize: 15, color: LedgerColors.muted))),
            const SizedBox(width: 12),
            Flexible(
                child: PrivacyAwareText('${plan.newGifts} 笔',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        fontSize: 30,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: LedgerColors.ink,
                        fontFeatures: ledgerTabularFigures))),
          ]),
          const SizedBox(height: 20),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: _metric('新增联系人', '${plan.newGuests} 位')),
            const SizedBox(width: 16),
            Expanded(child: _metric('新增活动', '${plan.newBooks} 本')),
          ]),
          const SizedBox(height: 20),
          const Divider(height: 1, color: LedgerColors.line),
          const SizedBox(height: 8),
          _detail('已存在，跳过', '${plan.duplicates} 项'),
          _detail('随备份携带凭证', '${plan.attachmentEntries.length} 张'),
          if (plan.repairableAttachmentIds.isNotEmpty)
            _detail('可修复丢失或损坏凭证', '${plan.repairableAttachmentIds.length} 张',
                repair: true),
        ]),
      );

  Widget _metric(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: LedgerColors.muted)),
          const SizedBox(height: 5),
          PrivacyAwareText(value,
              style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  color: LedgerColors.ink,
                  fontFeatures: ledgerTabularFigures)),
        ],
      );

  Widget _detail(String label, String value, {bool repair = false}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color:
                          repair ? LedgerColors.green : LedgerColors.muted))),
          const SizedBox(width: 12),
          PrivacyAwareText(value,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: repair ? LedgerColors.green : LedgerColors.ink,
                  fontFeatures: ledgerTabularFigures)),
        ]),
      );
}

class BackupProtectionNote extends StatelessWidget {
  const BackupProtectionNote({super.key});

  @override
  Widget build(BuildContext context) => const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.shield_outlined,
                size: 18, color: LedgerColors.muted),
          ),
          SizedBox(width: 10),
          Expanded(
              child: Text('预检不会修改账本。确认后先保存恢复前快照，再追加合并；现有记录不会被清空。',
                  style: TextStyle(
                      fontSize: 13, height: 1.6, color: LedgerColors.muted))),
        ],
      );
}

class BackupCompletedPanel extends StatelessWidget {
  const BackupCompletedPanel(
      {super.key, required this.newGifts, required this.repaired});
  final int newGifts;
  final int repaired;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(children: [
          Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: LedgerColors.green.withValues(alpha: .08),
                  shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded,
                  size: 32, color: LedgerColors.green)),
          const SizedBox(height: 20),
          const Text('恢复已完成',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: LedgerColors.ink)),
          const SizedBox(height: 12),
          PrivacyAwareText('新增 $newGifts 笔往来 · 修复 $repaired 张凭证',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15, height: 1.6, color: LedgerColors.muted)),
          const SizedBox(height: 24),
          const Divider(height: 1, color: LedgerColors.line),
          const SizedBox(height: 16),
          const Text('需要留存本次操作前的状态？\n可在导出菜单中保存恢复前快照。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, height: 1.6, color: LedgerColors.muted)),
        ]),
      );
}
