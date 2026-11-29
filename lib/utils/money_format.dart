/// 金额先按分舍入，与核账合计保持一致；不附加币种或收送符号。
String formatMoney(double amount) {
  final scaled = amount * 100;
  // 非有限旧数据不能显示成零，交由上层校验和修复。
  if (!scaled.isFinite) return '—';
  final cents = scaled.round();
  final absolute = cents.abs();
  final whole = absolute ~/ 100;
  final remainder = absolute % 100;
  final sign = cents < 0 ? '-' : '';
  if (remainder == 0) return '$sign$whole';
  return '$sign$whole.${remainder.toString().padLeft(2, '0')}';
}
