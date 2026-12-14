import 'package:flutter/material.dart';

import '../../models/ledger/paste_preview.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

class PastePreviewRow extends StatelessWidget {
  const PastePreviewRow({
    super.key,
    required this.line,
    required this.isExcluded,
    required this.isDuplicate,
    required this.isConfirmed,
    required this.onEdit,
    required this.onToggleExcluded,
    required this.onConfirmDuplicate,
    this.paymentField,
    this.deferDuplicateReview = false,
  });

  final PasteLine line;
  final bool isExcluded;
  final bool isDuplicate;
  final bool isConfirmed;
  final VoidCallback onEdit;
  final VoidCallback onToggleExcluded;
  final VoidCallback onConfirmDuplicate;
  final Widget? paymentField;
  final bool deferDuplicateReview;

  @override
  Widget build(BuildContext context) {
    final hasError = line.error != null;
    final needsConfirmation =
        isDuplicate && !isConfirmed && !isExcluded && !deferDuplicateReview;
    final stateColor = isExcluded
        ? LedgerColors.of(context).muted
        : hasError
            ? AppTheme.colors(context).error
            : needsConfirmation
                ? AppTheme.colors(context).accent
                : LedgerColors.of(context).green;
    return Container(
      key: ValueKey('paste-line-${line.lineNumber}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 0),
      decoration: BoxDecoration(
        color: isExcluded
            ? LedgerColors.of(context).inset
            : LedgerColors.of(context).surface,
        border:
            Border(bottom: BorderSide(color: LedgerColors.of(context).line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIdentity(context),
          if (hasError || isDuplicate || isExcluded) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                      isExcluded
                          ? Icons.remove_circle_outline
                          : hasError || needsConfirmation
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline,
                      color: stateColor,
                      size: 16)),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(
                isExcluded
                    ? '已排除，不会录入'
                    : line.error ??
                        (deferDuplicateReview
                            ? '姓名与金额相同，确认联系人后核对是否重复'
                            : isConfirmed
                                ? '已确认：保留这笔重复记录'
                                : '同姓名、同金额，请确认是否重复'),
                style: TextStyle(color: stateColor, fontSize: 13, height: 1.5),
              )),
            ]),
          ],
          if (paymentField != null && !hasError && !isExcluded) ...[
            const SizedBox(height: 8),
            paymentField!,
          ],
          Wrap(
            spacing: 2,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                style: _secondaryStyle(context),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('修改'),
              ),
              TextButton(
                onPressed: onToggleExcluded,
                style: _secondaryStyle(context),
                child: Text(isExcluded ? '重新加入' : '排除'),
              ),
              if (needsConfirmation)
                TextButton(
                  onPressed: onConfirmDuplicate,
                  style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: AppTheme.colors(context).accent,
                      textStyle: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                  child: const Text('确认保留'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  ButtonStyle _secondaryStyle(BuildContext context) => TextButton.styleFrom(
        foregroundColor: LedgerColors.of(context).muted,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
      );

  Widget _buildIdentity(BuildContext context) {
    final record = line.record;
    final name = PrivacyAwareText(
      record?.name ?? line.source,
      mask: '联系人',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: isExcluded
              ? LedgerColors.of(context).muted
              : LedgerColors.of(context).ink),
    );
    final amount = record == null
        ? null
        : PrivacyAwareText(
            '¥${formatPasteAmount(record.amountCents)}',
            style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: isExcluded
                    ? LedgerColors.of(context).muted
                    : LedgerColors.of(context).ink,
                fontFeatures: ledgerTabularFigures),
          );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
          width: 30,
          child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('${line.lineNumber}'.padLeft(2, '0'),
                  style: TextStyle(
                      fontSize: 12,
                      color: LedgerColors.of(context).muted,
                      fontFeatures: ledgerTabularFigures)))),
      Expanded(child: LayoutBuilder(builder: (context, constraints) {
        final stack = constraints.maxWidth < 270 ||
            MediaQuery.textScalerOf(context).scale(16) > 20;
        if (amount == null) return name;
        return stack
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, const SizedBox(height: 4), amount])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: name),
                const SizedBox(width: 12),
                Flexible(child: amount)
              ]);
      })),
    ]);
  }
}
