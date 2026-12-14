import 'package:flutter/material.dart';

import '../../models/gift.dart';
import '../../models/guest.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

/// 档案头部只保留身份信息，备注不再独占一张卡片。
class ContactIdentityPanel extends StatelessWidget {
  const ContactIdentityPanel({super.key, required this.contact});
  final Guest contact;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.person_outline_rounded,
                size: 16, color: LedgerColors.of(context).red),
            const SizedBox(width: 7),
            PrivacyAwareText('亲友档案 · ${contact.id}',
                mask: '亲友档案',
                style: TextStyle(
                    fontSize: 12,
                    color: LedgerColors.of(context).muted,
                    fontFeatures: ledgerTabularFigures)),
          ]),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PrivacyAwareText(contact.name,
                  mask: '联系人',
                  style: TextStyle(
                      fontSize: 30,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.of(context).ink)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: LedgerColors.of(context).inset,
                    borderRadius: BorderRadius.circular(6)),
                child: PrivacyAwareText(contact.relationship,
                    mask: '关系',
                    style: TextStyle(
                        fontSize: 13, color: LedgerColors.of(context).muted)),
              ),
            ],
          ),
          if (contact.aliases.isNotEmpty) ...[
            const SizedBox(height: 10),
            PrivacyAwareText('也叫 ${contact.aliases.join('、')}',
                mask: '别名已隐藏',
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: LedgerColors.of(context).muted)),
          ],
          if (contact.phone?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            PrivacyAwareText(contact.phone!,
                mask: '联系方式已隐藏',
                style: TextStyle(
                    fontSize: 14,
                    color: LedgerColors.of(context).muted,
                    fontFeatures: ledgerTabularFigures)),
          ],
          if (contact.note?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            PrivacyAwareText(contact.note!,
                mask: '备注已隐藏',
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: LedgerColors.of(context).muted)),
          ],
        ],
      );
}

/// 同一纸面内展示收送，避免两个大数字卡片挤掉往来明细。
class ContactBalanceSummary extends StatelessWidget {
  const ContactBalanceSummary(
      {super.key, required this.received, required this.sent});
  final int received;
  final int sent;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context);
          final longest = [received, sent]
              .map((value) => '¥${(value / 100).toStringAsFixed(2)}'.length)
              .reduce((a, b) => a > b ? a : b);
          final narrow = constraints.maxWidth < 270 ||
              scale.scale(16) > 22 ||
              longest * scale.scale(14) > (constraints.maxWidth - 20) / 2;
          final incoming =
              _amount(context, '累计收礼', received, Icons.south_west_rounded);
          final outgoing =
              _amount(context, '累计送礼', sent, Icons.north_east_rounded);
          if (narrow) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  incoming,
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Divider(
                          height: 1, color: LedgerColors.of(context).line)),
                  outgoing,
                ]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: incoming),
            const SizedBox(width: 20),
            Expanded(child: outgoing),
          ]);
        }),
      );

  Widget _amount(
          BuildContext context, String label, int cents, IconData icon) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 15, color: LedgerColors.of(context).muted),
            const SizedBox(width: 5),
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 13, color: LedgerColors.of(context).muted))),
          ]),
          const SizedBox(height: 8),
          PrivacyAwareText('¥${(cents / 100).toStringAsFixed(2)}',
              style: TextStyle(
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: LedgerColors.of(context).ink,
                  fontFeatures: ledgerTabularFigures)),
        ],
      );
}

class ContactHistoryRow extends StatelessWidget {
  const ContactHistoryRow({
    super.key,
    required this.gift,
    required this.date,
    required this.onAttachments,
    required this.isLast,
  });
  final Gift gift;
  final String date;
  final VoidCallback? onAttachments;
  final bool isLast;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 21),
            child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: gift.isReceived
                        ? LedgerColors.of(context).red
                        : LedgerColors.of(context).muted)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
              decoration: BoxDecoration(
                  border: isLast
                      ? null
                      : Border(
                          bottom: BorderSide(
                              color: LedgerColors.of(context).line))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(date,
                      style: TextStyle(
                          fontSize: 12,
                          color: LedgerColors.of(context).muted,
                          fontFeatures: ledgerTabularFigures)),
                  const SizedBox(height: 7),
                  LayoutBuilder(builder: (context, constraints) {
                    final title = PrivacyAwareText(gift.eventType,
                        mask: '事由',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: LedgerColors.of(context).ink));
                    final amount = PrivacyAwareText(
                        '${gift.isReceived ? '+' : '−'} ¥${gift.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                            fontSize: 18,
                            height: 1.3,
                            fontWeight: FontWeight.w600,
                            color: LedgerColors.of(context).ink,
                            fontFeatures: ledgerTabularFigures));
                    if (constraints.maxWidth < 280 ||
                        MediaQuery.textScalerOf(context).scale(16) > 22) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, const SizedBox(height: 6), amount]);
                    }
                    return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: title),
                          const SizedBox(width: 12),
                          amount
                        ]);
                  }),
                  if (gift.note?.isNotEmpty == true) ...[
                    const SizedBox(height: 7),
                    PrivacyAwareText(gift.note!,
                        mask: '备注已隐藏',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: LedgerColors.of(context).muted)),
                  ],
                  Row(children: [
                    Expanded(
                        child: Text(
                            '${gift.isReceived ? '收礼' : '送礼'} · ${gift.isReturned ? '已处理' : '待处理'}',
                            style: TextStyle(
                                fontSize: 12,
                                color: LedgerColors.of(context).muted))),
                    IconButton(
                      tooltip: '查看或添加凭证',
                      onPressed: onAttachments,
                      icon: Icon(Icons.receipt_long_outlined,
                          size: 19, color: LedgerColors.of(context).muted),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ],
      );
}
