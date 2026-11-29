import 'dart:convert';
import 'dart:math';

const absentValue = Object();
final Random _stableIdRandom = Random.secure();

List<String> decodeStringList(dynamic value) {
  if (value == null) return const [];
  final decoded = value is String ? jsonDecode(value) : value;
  if (decoded is! List || decoded.any((item) => item is! String)) {
    throw const FormatException('列表字段格式错误');
  }
  return List<String>.unmodifiable(decoded.cast<String>());
}

String newStableId() {
  // 保留128位安全随机性，每段生成32位，避免逐字节请求随机数。
  return List.generate(
      4,
      (_) => _stableIdRandom
          .nextInt(0x100000000)
          .toRadixString(16)
          .padLeft(8, '0')).join();
}

class PaymentMethods {
  static const labels = <String, String>{
    'unknown': '未分类',
    'cash': '现金',
    'wechat': '微信',
    'alipay': '支付宝',
    'bank': '银行转账',
    'other': '其他',
  };
  static bool isValid(String value) => labels.containsKey(value);
}
