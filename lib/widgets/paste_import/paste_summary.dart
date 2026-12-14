import 'package:flutter/material.dart';

import '../../models/ledger/paste_preview.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

class PasteSummary extends StatelessWidget {
  const PasteSummary({super.key, required this.selection});

  final PasteSelection selection;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: LedgerColors.of(context).inset,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Text('本次待录入',
                      style: TextStyle(
                          fontSize: 13,
                          color: LedgerColors.of(context).muted))),
              const SizedBox(width: 12),
              Flexible(
                  child: Text('${selection.records.length} 笔有效记录',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          fontSize: 13,
                          color: LedgerColors.of(context).muted,
                          fontFeatures: ledgerTabularFigures))),
            ]),
            const SizedBox(height: 5),
            PrivacyAwareText('¥${formatPasteAmount(selection.totalCents)}',
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: LedgerColors.of(context).ink,
                    fontFeatures: ledgerTabularFigures)),
            if (selection.excludedCount > 0 ||
                selection.invalidCount > 0 ||
                selection.pendingDuplicateCount > 0) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  if (selection.excludedCount > 0)
                    Text('已排除 ${selection.excludedCount} 行',
                        style: TextStyle(
                            fontSize: 13,
                            color: LedgerColors.of(context).muted)),
                  if (selection.invalidCount > 0)
                    Text('${selection.invalidCount} 行需修改',
                        style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.colors(context).error)),
                  if (selection.pendingDuplicateCount > 0)
                    Text('${selection.pendingDuplicateCount} 行疑似重复',
                        style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.colors(context).accent)),
                ],
              ),
            ],
          ],
        ),
      );
}
