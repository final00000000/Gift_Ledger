import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy_aware_text.dart';
import 'reconciliation_values.dart';

class ReconciliationChannelCard extends StatelessWidget {
  const ReconciliationChannelCard({
    super.key,
    required this.channel,
    required this.controller,
    required this.onChanged,
    required this.onViewRecords,
    this.readOnly = false,
  });

  final ReconciliationChannel channel;
  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onViewRecords;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final actual = parseReconciliationCents(controller.text);
    final difference = actual == null ? null : actual - channel.amountCents;
    final matched = difference == 0;
    final unknown = channel.method == 'unknown';
    final statusColor = matched
        ? LedgerColors.green
        : difference != null
            ? AppTheme.errorColor
            : LedgerColors.muted;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: LedgerColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: !readOnly && matched
                ? LedgerColors.green.withValues(alpha: .4)
                : LedgerColors.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _heading(),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final stacked = constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(16) > 20;
          final amount = _amount();
          final input = _input(actual, matched);
          if (readOnly || unknown) return amount;
          if (stacked) {
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [amount, const SizedBox(height: 14), input]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: amount),
            const SizedBox(width: 16),
            Expanded(child: input),
          ]);
        }),
        if (!readOnly && unknown) ...[
          const SizedBox(height: 12),
          const Text('先为这组记录补齐收付款方式，再核对金额。',
              style: TextStyle(
                  fontSize: 14, height: 1.5, color: AppTheme.accentTextColor)),
        ],
        const SizedBox(height: 10),
        const Divider(height: 1, color: LedgerColors.line),
        LayoutBuilder(builder: (context, constraints) {
          final status = _status(difference, statusColor, unknown);
          final action = TextButton(
            onPressed: onViewRecords,
            style: TextButton.styleFrom(
              foregroundColor: LedgerColors.muted,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('查看该渠道记录', style: TextStyle(fontSize: 13)),
              SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 18),
            ]),
          );
          if (constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(14) > 18) {
            return Wrap(
                spacing: 12,
                runSpacing: 0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [status, action]);
          }
          return Row(children: [Expanded(child: status), action]);
        }),
      ]),
    );
  }

  Widget _heading() => Row(children: [
        Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: LedgerColors.inset,
                borderRadius: BorderRadius.circular(8)),
            child: Icon(_channelIcon, size: 18, color: LedgerColors.ink)),
        const SizedBox(width: 10),
        Expanded(
            child: Text(channel.label,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: LedgerColors.ink))),
        const SizedBox(width: 8),
        Text('${channel.count} 笔 · ${channel.isReceived ? '收礼' : '送礼'}',
            style: const TextStyle(
                fontSize: 13,
                color: LedgerColors.muted,
                fontFeatures: ledgerTabularFigures)),
      ]);

  IconData get _channelIcon => switch (channel.method) {
        'cash' => Icons.payments_outlined,
        'wechat' => Icons.chat_bubble_outline_rounded,
        'alipay' => Icons.account_balance_wallet_outlined,
        'bank' => Icons.account_balance_outlined,
        'unknown' => Icons.help_outline_rounded,
        _ => Icons.receipt_long_outlined,
      };

  Widget _amount() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('账面金额',
              style: TextStyle(fontSize: 13, color: LedgerColors.muted)),
          const SizedBox(height: 6),
          PrivacyAwareText('¥ ${reconciliationAmount(channel.amountCents)}',
              style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: LedgerColors.ink,
                  fontFeatures: ledgerTabularFigures)),
        ],
      );

  Widget _input(int? actual, bool matched) => TextField(
        key: ValueKey('actual-${channel.key}'),
        controller: controller,
        onChanged: (_) => onChanged(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(
            fontSize: 17,
            color: LedgerColors.ink,
            fontWeight: FontWeight.w600,
            fontFeatures: ledgerTabularFigures),
        decoration: ledgerInputDecoration(
          labelText: '实际核对金额',
          hintText: '填写金额',
          prefixText: '¥ ',
          fillColor: LedgerColors.paper,
          enabledBorderColor: matched
              ? LedgerColors.green.withValues(alpha: .45)
              : LedgerColors.line,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          errorText: controller.text.isNotEmpty && actual == null
              ? '请输入不超过两位小数的非负金额'
              : null,
          errorMaxLines: 3,
        ),
      );

  Widget _status(int? difference, Color color, bool unknown) {
    final text = readOnly
        ? '已封账，仅供查看'
        : unknown
            ? '待分类'
            : difference == null
                ? '待核对'
                : difference == 0
                    ? '金额一致'
                    : '差额 ¥ ${reconciliationAmount(difference)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
            readOnly
                ? Icons.lock_outline_rounded
                : difference == 0
                    ? Icons.check_circle_outline_rounded
                    : Icons.circle_outlined,
            size: 15,
            color: color),
        const SizedBox(width: 6),
        Flexible(
            child: PrivacyAwareText(text,
                style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w500,
                    fontFeatures: ledgerTabularFigures))),
      ]),
    );
  }
}
