import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/utils/money_format.dart';

void main() {
  test('整数金额保持紧凑，含角分金额保留两位', () {
    expect(formatMoney(0), '0');
    expect(formatMoney(500), '500');
    expect(formatMoney(88.88), '88.88');
    expect(formatMoney(8.5), '8.50');
    expect(formatMoney(0.01), '0.01');
    expect(formatMoney(999999999.99), '999999999.99');
  });

  test('按分舍入消除浮点累加尾数并规范零', () {
    expect(formatMoney(0.1 + 0.2), '0.30');
    expect(formatMoney(12.346), '12.35');
    expect(formatMoney(12.344), '12.34');
    expect(formatMoney(-0.001), '0');
    expect(formatMoney(-0.0), '0');
  });

  test('负数差额保留符号，非法值不伪装成零', () {
    expect(formatMoney(-2.04), '-2.04');
    expect(formatMoney(-500), '-500');
    expect(formatMoney(double.nan), '—');
    expect(formatMoney(double.infinity), '—');
    expect(formatMoney(double.negativeInfinity), '—');
  });
}
