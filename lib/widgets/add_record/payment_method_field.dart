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
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool cardSurface;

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
      initialValue: PaymentMethods.isValid(value) ? value : 'unknown',
      compactTile: true,
      leadingIcon: Icons.account_balance_wallet_rounded,
      tileColor: cardSurface ? context.ledgerColors.surface : context.ledgerColors.inset,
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
      decoration: const InputDecoration(labelText: '收付款渠道'),
      items: PaymentMethods.labels.entries
          .map((entry) =>
              DropdownMenuItem(value: entry.key, child: Text(entry.value)))
          .toList(growable: false),
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}
