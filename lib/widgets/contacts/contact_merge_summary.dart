import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

import '../../models/guest.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

class ContactMergeSummary extends StatelessWidget {
  const ContactMergeSummary(
      {super.key,
      required this.source,
      required this.target,
      required this.sourceCount,
      required this.targetCount});
  final Guest source;
  final Guest target;
  final int sourceCount;
  final int targetCount;

  @override
  Widget build(BuildContext context) => LedgerSurface(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _person(context, '迁出档案', source, sourceCount, retained: false),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: context.ledgerColors.line)),
          _person(context, '保留档案', target, targetCount, retained: true),
          const SizedBox(height: 16),
          Text('保留编号 ${target.id}，合并后共 ${sourceCount + targetCount} 笔。',
              style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: context.ledgerColors.muted,
                  fontFeatures: ledgerTabularFigures)),
          const SizedBox(height: 4),
          Text('仅调整记录归属，金额、日期与还礼关联保持不变。',
              style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: context.ledgerColors.muted)),
        ]),
      );

  Widget _person(BuildContext context, String label, Guest contact, int count,
          {required bool retained}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: retained ? FontWeight.w600 : FontWeight.w400,
                  color: retained
                      ? context.ledgerColors.red
                      : context.ledgerColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
                child: PrivacyAwareText(contact.name,
                    mask: '联系人',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: context.ledgerColors.ink))),
            const SizedBox(width: 12),
            Text('$count 笔',
                style: TextStyle(
                    fontSize: 13,
                    color: context.ledgerColors.muted,
                    fontFeatures: ledgerTabularFigures)),
          ]),
          const SizedBox(height: 4),
          PrivacyAwareText(contact.relationship,
              mask: '关系',
              style:
                  TextStyle(fontSize: 13, color: context.ledgerColors.muted)),
        ],
      );
}
