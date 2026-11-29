import 'package:flutter/material.dart';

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
          _person('迁出档案', source, sourceCount, retained: false),
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: LedgerColors.line)),
          _person('保留档案', target, targetCount, retained: true),
          const SizedBox(height: 16),
          Text('保留编号 ${target.id}，合并后共 ${sourceCount + targetCount} 笔。',
              style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: LedgerColors.muted,
                  fontFeatures: ledgerTabularFigures)),
          const SizedBox(height: 4),
          const Text('仅调整记录归属，金额、日期与还礼关联保持不变。',
              style: TextStyle(
                  fontSize: 13, height: 1.5, color: LedgerColors.muted)),
        ]),
      );

  Widget _person(String label, Guest contact, int count,
          {required bool retained}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: retained ? FontWeight.w600 : FontWeight.w400,
                  color: retained ? LedgerColors.red : LedgerColors.muted)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
                child: PrivacyAwareText(contact.name,
                    mask: '联系人',
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: LedgerColors.ink))),
            const SizedBox(width: 12),
            Text('$count 笔',
                style: const TextStyle(
                    fontSize: 13,
                    color: LedgerColors.muted,
                    fontFeatures: ledgerTabularFigures)),
          ]),
          const SizedBox(height: 4),
          PrivacyAwareText(contact.relationship,
              mask: '关系',
              style: const TextStyle(fontSize: 13, color: LedgerColors.muted)),
        ],
      );
}
