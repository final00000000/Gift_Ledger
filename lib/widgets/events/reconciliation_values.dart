import '../../models/gift.dart';
import '../../models/ledger/model_values.dart';

/// 收入与支出分开核对，金额先转为整数分再相加。
class ReconciliationChannel {
  const ReconciliationChannel({
    required this.method,
    required this.isReceived,
    required this.count,
    required this.amountCents,
  });

  final String method;
  final bool isReceived;
  final int count;
  final int amountCents;
  String get key => '$method:${isReceived ? 'in' : 'out'}';
  String get label => PaymentMethods.labels[method] ?? '未分类';
}

List<ReconciliationChannel> groupReconciliation(List<Gift> gifts) {
  final amounts = <(String, bool), int>{};
  final counts = <(String, bool), int>{};
  for (final gift in gifts) {
    final key = (gift.paymentMethod, gift.isReceived);
    amounts[key] = (amounts[key] ?? 0) + (gift.amount * 100).round();
    counts[key] = (counts[key] ?? 0) + 1;
  }
  return [
    for (final method in PaymentMethods.labels.keys)
      for (final received in [true, false])
        if (counts.containsKey((method, received)))
          ReconciliationChannel(
            method: method,
            isReceived: received,
            count: counts[(method, received)]!,
            amountCents: amounts[(method, received)]!,
          ),
  ];
}

int? parseReconciliationCents(String value) {
  final text = value.trim();
  if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final whole = int.parse(parts.first);
  final decimal = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  return whole * 100 + decimal;
}

String reconciliationAmount(int cents) {
  final sign = cents < 0 ? '-' : '';
  final value = cents.abs();
  return '$sign${value ~/ 100}.${(value % 100).toString().padLeft(2, '0')}';
}
