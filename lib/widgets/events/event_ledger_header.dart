import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/event_book.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';

/// 活动封面：时间、状态与收送汇总属于同一份礼簿，不再分散成多层卡片。
class EventLedgerHeader extends StatelessWidget {
  const EventLedgerHeader({
    super.key,
    required this.book,
    required this.count,
    required this.received,
    required this.sent,
    required this.onReview,
  });
  final EventBook book;
  final int count;
  final double received;
  final double sent;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: LedgerSurface(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('往来礼簿',
                  style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 2,
                      color: LedgerColors.of(context).red,
                      fontWeight: FontWeight.w700)),
              const Spacer(),
              _ClosedStamp(isClosed: book.isClosed),
            ]),
            const SizedBox(height: 16),
            PrivacyAwareText(book.name,
                mask: '活动簿',
                style: TextStyle(
                    fontSize: 25,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: LedgerColors.of(context).ink)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, runSpacing: 4, children: [
              Text(DateFormat('yyyy.MM.dd').format(book.date),
                  style: TextStyle(
                      fontSize: 13,
                      color: LedgerColors.of(context).muted,
                      fontFeatures: ledgerTabularFigures)),
              PrivacyAwareText(book.type,
                  mask: '事由',
                  style: TextStyle(
                      fontSize: 13, color: LedgerColors.of(context).muted)),
            ]),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child:
                    Divider(height: 1, color: LedgerColors.of(context).line)),
            LayoutBuilder(builder: (context, constraints) {
              final stacked = constraints.maxWidth < 270 ||
                  MediaQuery.textScalerOf(context).scale(16) > 20;
              if (stacked) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _amount(context, '收礼合计', received),
                      const SizedBox(height: 16),
                      _amount(context, '送礼合计', sent),
                    ]);
              }
              return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _amount(context, '收礼合计', received)),
                    const SizedBox(width: 20),
                    Expanded(child: _amount(context, '送礼合计', sent)),
                  ]);
            }),
            if (book.note?.isNotEmpty ?? false) ...[
              const SizedBox(height: 16),
              PrivacyAwareText(book.note!,
                  mask: '备注已隐藏',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      color: LedgerColors.of(context).muted,
                      height: 1.5)),
            ],
            const SizedBox(height: 16),
            Divider(height: 1, color: LedgerColors.of(context).line),
            Wrap(
                spacing: 12,
                runSpacing: 0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('共 $count 笔往来',
                      style: TextStyle(
                          fontSize: 13,
                          color: LedgerColors.of(context).muted,
                          fontFeatures: ledgerTabularFigures)),
                  TextButton.icon(
                    onPressed: onReview,
                    style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4)),
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: Text(book.isClosed ? '查看核账 · 重新开启' : '核对收付款'),
                  ),
                ]),
          ]),
        ),
      );

  Widget _amount(BuildContext context, String label, double value) {
    final title = Text(label,
        style: TextStyle(color: LedgerColors.of(context).muted, fontSize: 13));
    final amount = PrivacyAwareText('¥ ${value.toStringAsFixed(2)}',
        style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            color: LedgerColors.of(context).ink,
            fontFeatures: ledgerTabularFigures));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      title,
      const SizedBox(height: 6),
      amount,
    ]);
  }
}

class _ClosedStamp extends StatelessWidget {
  const _ClosedStamp({required this.isClosed});
  final bool isClosed;
  @override
  Widget build(BuildContext context) => LedgerStatusTag(
        label: isClosed ? '已封账' : '记录中',
        icon: isClosed ? Icons.lock_outline_rounded : Icons.edit_note_rounded,
        color: isClosed
            ? LedgerColors.of(context).green
            : LedgerColors.of(context).muted,
        backgroundColor: LedgerColors.of(context).surface,
        borderColor: isClosed
            ? LedgerColors.of(context).green.withValues(alpha: .4)
            : LedgerColors.of(context).line,
      );
}
