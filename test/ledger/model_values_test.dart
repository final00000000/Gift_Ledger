import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/ledger/model_values.dart';

void main() {
  test('持久身份保持32位小写十六进制且连续生成不重复', () {
    final ids = List.generate(1000, (_) => newStableId());
    expect(ids, everyElement(matches(RegExp(r'^[0-9a-f]{32}$'))));
    expect(ids.toSet().length, ids.length);
  });
}
