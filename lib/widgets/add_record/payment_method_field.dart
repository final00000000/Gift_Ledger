import 'package:flutter/material.dart';
import 'package:gift_ledger/widgets/app_selection.dart';

import '../../models/ledger/model_values.dart';
import '../../theme/app_theme.dart';

class PaymentMethodField extends StatelessWidget {
  const PaymentMethodField({
    super.key,
    required this.value,
    required this.onChanged,
    this.cardSurface = false,
    this.defaultValue,
    this.label = '收付款渠道',
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool cardSurface;
  final String? defaultValue;
  final String label;

  static const _channelIcons = <String, IconData>{
    'unknown': Icons.help_outline_rounded,
    'cash': Icons.payments_outlined,
    'wechat': Icons.chat_bubble_outline_rounded,
    'alipay': Icons.account_balance_wallet_outlined,
    'bank': Icons.account_balance_outlined,
    'other': Icons.more_horiz_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return AppSelectionField<String>(
      key: ValueKey('payment-method-$value'),
      initialValue: value == 'default' && defaultValue != null
          ? 'default'
          : PaymentMethods.isValid(value)
              ? value
              : 'unknown',
      compactTile: true,
      leadingIcon: Icons.account_balance_wallet_rounded,
      tileColor: cardSurface
          ? AppTheme.colors(context).surface
          : AppTheme.colors(context).background,
      tileShadow: cardSurface
          ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                offset: const Offset(0, 4),
                blurRadius: 12,
              ),
            ]
          : null,
      sheetSubtitle: '选择这笔往来的收付款方式',
      itemIcons: _channelIcons,
      decoration: InputDecoration(labelText: label),
      items: [
        if (defaultValue != null)
          DropdownMenuItem(
              value: 'default',
              child: Text(
                  '跟随默认 · ${PaymentMethods.labels[defaultValue] ?? '未分类'}')),
        ...PaymentMethods.labels.entries.map((entry) =>
            DropdownMenuItem(value: entry.key, child: Text(entry.value))),
      ],
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}
