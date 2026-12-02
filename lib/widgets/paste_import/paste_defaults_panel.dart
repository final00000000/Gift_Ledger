import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

import '../ledger/ledger_primitives.dart';

/// 预览阶段收起已选的统一设置，让名单成为首屏的主要内容。
class PasteDefaultsPanel extends StatelessWidget {
  const PasteDefaultsPanel(
      {super.key,
      required this.isReceived,
      required this.paymentMethod,
      required this.paymentMethods,
      required this.compact,
      required this.enabled,
      required this.onReceivedChanged,
      required this.onPaymentChanged});

  final bool isReceived;
  final String paymentMethod;
  final Map<String, String> paymentMethods;
  final bool compact;
  final bool enabled;
  final ValueChanged<bool> onReceivedChanged;
  final ValueChanged<String> onPaymentChanged;

  @override
  Widget build(BuildContext context) {
    if (!compact) return _fields(context);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const ValueKey('paste-defaults'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
        dense: true,
        minTileHeight: 48,
        title: Text(
            '${isReceived ? '收礼' : '送礼'} · ${paymentMethods[paymentMethod]}',
            style: TextStyle(
                fontSize: 14,
                color: context.ledgerColors.ink,
                fontWeight: FontWeight.w500)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('统一设置',
              style:
                  TextStyle(fontSize: 13, color: context.ledgerColors.muted)),
          const SizedBox(width: 4),
          Icon(Icons.expand_more_rounded,
              size: 20, color: context.ledgerColors.muted),
        ]),
        children: [_fields(context)],
      ),
    );
  }

  Widget _fields(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final direction = DropdownButtonFormField<bool>(
            initialValue: isReceived,
            isExpanded: true,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(fontSize: 15, color: context.ledgerColors.ink),
            decoration: ledgerInputDecoration(context,
                labelText: '本次类型',
                fillColor: context.ledgerColors.surface,
                enabledBorderColor: context.ledgerColors.line),
            items: const [
              DropdownMenuItem(value: true, child: Text('收礼')),
              DropdownMenuItem(value: false, child: Text('送礼')),
            ],
            onChanged: enabled ? (value) => onReceivedChanged(value!) : null,
          );
          final payment = DropdownButtonFormField<String>(
            initialValue: paymentMethod,
            isExpanded: true,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(fontSize: 15, color: context.ledgerColors.ink),
            decoration: ledgerInputDecoration(context,
                labelText: '收付款方式',
                fillColor: context.ledgerColors.surface,
                enabledBorderColor: context.ledgerColors.line),
            items: paymentMethods.entries
                .map((entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: enabled ? (value) => onPaymentChanged(value!) : null,
          );
          final stack = constraints.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(15) > 19;
          return stack
              ? Column(
                  children: [direction, const SizedBox(height: 12), payment])
              : Row(children: [
                  Expanded(child: direction),
                  const SizedBox(width: 12),
                  Expanded(child: payment)
                ]);
        },
      );
}
