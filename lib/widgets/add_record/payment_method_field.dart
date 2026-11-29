import 'package:flutter/material.dart';

import '../../models/ledger/model_values.dart';
import '../../theme/app_theme.dart';

class PaymentMethodField extends StatelessWidget {
  const PaymentMethodField(
      {super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey('payment-method-$value'),
      initialValue: PaymentMethods.isValid(value) ? value : 'unknown',
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: '收付款渠道',
        prefixIcon: Icon(Icons.account_balance_wallet_outlined),
        filled: true,
        fillColor: AppTheme.backgroundColor,
        border: OutlineInputBorder(),
      ),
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
