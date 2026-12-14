import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/gift.dart';
import '../../services/attachments/attachment_store.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';
import 'receipt_image.dart';

class ReceiptContextCard extends StatelessWidget {
  const ReceiptContextCard(
      {super.key, required this.gift, required this.closed});
  final Gift gift;
  final bool closed;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.receipt_long_outlined,
                size: 18, color: LedgerColors.of(context).red),
            const SizedBox(width: 8),
            Expanded(
                child: Text('这笔往来的凭证',
                    style: TextStyle(
                        fontSize: 14, color: LedgerColors.of(context).muted))),
            if (closed)
              LedgerStatusTag(
                  label: '已封账',
                  color: LedgerColors.of(context).green,
                  icon: Icons.lock_outline_rounded),
          ]),
          const SizedBox(height: 16),
          PrivacyAwareText(
              '${gift.isReceived ? '收礼' : '送礼'} · ¥${gift.amount.toStringAsFixed(2)}',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: LedgerColors.of(context).ink,
                  fontFeatures: ledgerTabularFigures)),
          const SizedBox(height: 8),
          PrivacyAwareText(
              '${gift.eventType}  ·  ${DateFormat('yyyy.MM.dd').format(gift.date)}',
              mask: '记录信息已隐藏',
              style: TextStyle(
                  fontSize: 14, color: LedgerColors.of(context).muted)),
          if (gift.note?.trim().isNotEmpty == true) ...[
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child:
                    Divider(height: 1, color: LedgerColors.of(context).line)),
            PrivacyAwareText(gift.note!,
                mask: '备注已隐藏',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: LedgerColors.of(context).muted)),
          ],
        ]),
      );
}

class ReceiptEmptyState extends StatelessWidget {
  const ReceiptEmptyState({super.key, required this.readOnly, this.onAdd});
  final bool readOnly;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        color: LedgerColors.of(context).inset,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(children: [
          Container(
              width: 68,
              height: 84,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: LedgerColors.of(context).surface,
                  border: Border.all(color: LedgerColors.of(context).line),
                  borderRadius: BorderRadius.circular(8)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        color: LedgerColors.of(context).red, size: 26),
                    const Spacer(),
                    Divider(height: 8, color: LedgerColors.of(context).line),
                    SizedBox(
                        width: 24,
                        child: Divider(
                            height: 8, color: LedgerColors.of(context).line))
                  ])),
          const SizedBox(height: 20),
          Text('还没有凭证',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: LedgerColors.of(context).ink)),
          const SizedBox(height: 8),
          Text(readOnly ? '这笔往来暂未附加图片。' : '留一张转账截图或礼簿照片，\n以后核对时更安心。',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: LedgerColors.of(context).muted)),
          if (!readOnly) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
                onPressed: onAdd,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: ledgerButtonShape,
                    side: BorderSide(color: LedgerColors.of(context).red)),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: const Text('选择图片')),
          ],
        ]),
      );
}

class ReceiptGalleryTile extends StatelessWidget {
  const ReceiptGalleryTile(
      {super.key,
      required this.id,
      required this.store,
      required this.index,
      required this.saved,
      required this.onPreview,
      this.onRemove});
  final String id;
  final AttachmentStore store;
  final int index;
  final bool saved;
  final VoidCallback onPreview;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Material(
        color: LedgerColors.of(context).surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: LedgerColors.of(context).line)),
        child: Column(children: [
          Expanded(
              child: Stack(fit: StackFit.expand, children: [
            InkWell(
                onTap: onPreview,
                child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: ReceiptImage(id: id, store: store))),
            Positioned(
                right: 8,
                bottom: 8,
                child: IgnorePointer(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: LedgerColors.of(context).surface,
                            borderRadius: BorderRadius.circular(6)),
                        child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(Icons.open_in_full_rounded,
                                size: 14,
                                color: LedgerColors.of(context).muted))))),
          ])),
          Divider(height: 1, color: LedgerColors.of(context).line),
          Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Row(children: [
                Expanded(
                    child: Text('凭证 ${index + 1}',
                        style: TextStyle(
                            color: LedgerColors.of(context).ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w600))),
                Text(saved ? '已保存' : '待保存',
                    style: TextStyle(
                        fontSize: 12,
                        color: saved
                            ? LedgerColors.of(context).muted
                            : LedgerColors.of(context).red)),
                if (onRemove != null)
                  IconButton(
                      tooltip: '移除凭证',
                      onPressed: onRemove,
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: LedgerColors.of(context).muted))
                else
                  const SizedBox(width: 12, height: 48),
              ])),
        ]),
      );
}
