import 'dart:convert';

import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../models/guest.dart';
import '../ledger/ledger_snapshot.dart' show hasCentPrecision;

const maxBackupBytes = 32 * 1024 * 1024;
const maxBackupRows = 100000;

Map<String, dynamic> decodeBackup(List<int> bytes) {
  if (bytes.isEmpty || bytes.length > maxBackupBytes) {
    throw const FormatException('备份为空或超过 32 MB，请选择较小的备份文件');
  }
  final data = jsonDecode(utf8.decode(bytes));
  if (data is! Map<String, dynamic>) {
    throw const FormatException('备份根节点必须为对象');
  }
  if (!['2.0', '3', '3.0'].contains(data['version'].toString())) {
    throw const FormatException('不支持此备份格式版本，请使用随礼记 2.0 或 3 版备份');
  }
  return data;
}

List<Map<String, dynamic>> backupRows(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null && key == 'eventBooks') return [];
  if (value is! List || value.length > maxBackupRows) {
    throw FormatException('$key 数据缺失或超过 10 万条');
  }
  final ids = <int>{};
  final stableIds = <String>{};
  return value.map((raw) {
    if (raw is! Map) throw FormatException('$key 包含无效记录');
    final row = Map<String, dynamic>.from(raw);
    if (row['id'] is! int || row['id'] <= 0 || !ids.add(row['id'] as int)) {
      throw FormatException('$key 包含缺失、重复或无效 ID');
    }
    final stable = row['stableId'];
    if (stable != null &&
        (stable is! String || stable.isEmpty || !stableIds.add(stable))) {
      throw FormatException('$key 包含重复或无效的稳定标识');
    }
    return _normalize(key, row);
  }).toList(growable: false);
}

Map<String, dynamic> _normalize(String key, Map<String, dynamic> row) {
  if (key == 'guests') {
    _requiredText(row, 'name');
    _requiredText(row, 'relationship');
    return Guest.fromMap(row).toMap();
  }
  if (key == 'eventBooks') {
    _requiredText(row, 'name');
    _requiredText(row, 'type');
    _date(row, 'date');
    _date(row, 'createdAt');
    _date(row, 'closedAt', optional: true);
    return EventBook.fromMap({...row, 'isClosed': _flag(row, 'isClosed')})
        .toMap();
  }
  final amount = row['amount'];
  if (amount is! num ||
      !amount.isFinite ||
      amount <= 0 ||
      amount > 999999999.99 ||
      !hasCentPrecision(amount)) {
    throw const FormatException('礼金金额必须是有效正数，最多保留两位小数，且不超过 999999999.99 元');
  }
  _requiredText(row, 'eventType');
  _date(row, 'date');
  _date(row, 'returnDueDate', optional: true);
  if (row['guestId'] is! int || row['guestId'] <= 0) {
    throw const FormatException('礼金缺少有效联系人 ID');
  }
  for (final key in ['eventBookId', 'relatedRecordId']) {
    if (row[key] != null && (row[key] is! int || row[key] <= 0)) {
      throw FormatException('礼金 $key 无效');
    }
  }
  return Gift.fromMap({
    ...row,
    'isReceived': _flag(row, 'isReceived', required: true),
    'isReturned': _flag(row, 'isReturned'),
  }).toMap();
}

void _requiredText(Map row, String key) {
  if (row[key] is! String || (row[key] as String).trim().isEmpty) {
    throw FormatException('字段 $key 不能为空');
  }
}

void _date(Map row, String key, {bool optional = false}) {
  if (optional && row[key] == null) return;
  if (row[key] is! String || DateTime.tryParse(row[key]) == null) {
    throw FormatException('字段 $key 不是有效日期');
  }
}

int _flag(Map row, String key, {bool required = false}) {
  final value = row[key];
  if (value == null && !required) return 0;
  if (value == true || value == 1) return 1;
  if (value == false || value == 0) return 0;
  throw FormatException('字段 $key 必须为布尔值或 0 / 1');
}
