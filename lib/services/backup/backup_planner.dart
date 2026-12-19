import 'dart:convert';
import 'package:crypto/crypto.dart';

import '../ledger/ledger_snapshot.dart';
import 'backup_plan.dart';
import 'backup_validation.dart';

/// 纯计算：预检不写库，按稳定身份匹配，不按姓名合并联系人。
class BackupPlanner {
  const BackupPlanner();

  BackupPlan preview(List<int> bytes, Map<String, dynamic> current) {
    final input = decodeBackup(bytes);
    final guests = backupRows(input, 'guests')
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    final books = backupRows(input, 'eventBooks')
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    final gifts = backupRows(input, 'gifts')
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    final errors = <String>[];
    var legacyIdentityCount = 0;
    for (final rows in [guests, books, gifts]) {
      legacyIdentityCount +=
          rows.where((row) => row['stableId'] == null).length;
    }
    late final String legacySource;
    if (legacyIdentityCount > 0) {
      legacySource = sha256
          .convert(utf8.encode(_canonical({
            'guests': guests,
            'eventBooks': books,
            'gifts': gifts,
          })))
          .toString();
    }
    final counters = current['nextIds'];
    if (counters != null && counters is! Map) {
      throw const FormatException('本机身份计数器格式错误');
    }
    final nextIds = <String, int>{};
    var merged = <String, dynamic>{'version': 3, 'nextIds': nextIds};
    final mappings = <String, Map<int, int>>{};
    final additions = <String, List<Map<String, dynamic>>>{};
    final existingRows = {
      for (final collection in ledgerCollections)
        collection: backupRows(current, collection),
    };
    var duplicates = 0;
    var possible = 0;
    for (final entry
        in {'guests': guests, 'eventBooks': books, 'gifts': gifts}.entries) {
      final existing = existingRows[entry.key]!;
      final index = <String, Map<String, dynamic>>{
        for (final row in existing)
          if (row['stableId'] != null) row['stableId'] as String: row,
      };
      var nextId =
          existing.fold<int>(0, (n, r) => r['id'] > n ? r['id'] as int : n) + 1;
      final highWater = counters is Map ? counters[entry.key] : null;
      if (highWater != null && (highWater is! int || highWater < 1)) {
        throw const FormatException('本机身份计数器格式错误');
      }
      if (highWater is int && highWater > nextId) nextId = highWater;
      final map = <int, int>{};
      final newRows = <Map<String, dynamic>>[];
      for (final row in entry.value) {
        final stable =
            row['stableId'] ?? 'legacy-$legacySource-${entry.key}-${row['id']}';
        final match = index[stable];
        final id = match?['id'] as int? ?? nextId++;
        map[row['id'] as int] = id;
        if (match != null) {
          duplicates++;
        } else {
          newRows.add({...row, 'id': id, 'stableId': stable});
        }
      }
      mappings[entry.key] = map;
      additions[entry.key] = newRows;
      merged[entry.key] = [...existing, ...newRows];
      nextIds[entry.key] = nextId;
    }
    final originalGiftIds = {for (final g in gifts) g['id'] as int};
    final giftsById = {for (final gift in gifts) gift['id'] as int: gift};
    for (final gift in gifts) {
      if (!mappings['guests']!.containsKey(gift['guestId'])) {
        errors.add('记录 ${gift['id']} 的联系人不在备份中');
      }
      if (gift['eventBookId'] != null &&
          !mappings['eventBooks']!.containsKey(gift['eventBookId'])) {
        errors.add('记录 ${gift['id']} 的活动不在备份中');
      }
      if (gift['relatedRecordId'] != null &&
          (!originalGiftIds.contains(gift['relatedRecordId']) ||
              gift['relatedRecordId'] == gift['id'])) {
        errors.add('记录 ${gift['id']} 的还礼关联无效');
        continue;
      }
      final relatedId = gift['relatedRecordId'] as int?;
      if (relatedId != null) {
        final partner = giftsById[relatedId];
        if (partner == null ||
            partner['relatedRecordId'] != gift['id'] ||
            partner['guestId'] != gift['guestId'] ||
            partner['isReceived'] == gift['isReceived'] ||
            partner['isReturned'] != 1 ||
            gift['isReturned'] != 1) {
          errors.add('记录 ${gift['id']} 的还礼关联必须是同一联系人的双向收送礼记录，且双方均标记已还');
        }
      }
    }
    for (final gift in additions['gifts']!) {
      gift['guestId'] = mappings['guests']![gift['guestId']];
      gift['eventBookId'] = mappings['eventBooks']![gift['eventBookId']];
      gift['relatedRecordId'] = mappings['gifts']![gift['relatedRecordId']];
    }
    // 稳定身份相同但内容不一致时，不覆盖用户当前数据。
    for (final entry
        in {'guests': guests, 'eventBooks': books, 'gifts': gifts}.entries) {
      final currentById = {
        for (final row in existingRows[entry.key]!) row['id']: row
      };
      for (final row in entry.value) {
        final id = mappings[entry.key]![row['id']];
        final match = currentById[id];
        if (match == null) continue;
        final mapped = {...row, 'id': id, 'stableId': match['stableId']};
        if (entry.key == 'gifts') {
          mapped['guestId'] = mappings['guests']![row['guestId']];
          mapped['eventBookId'] = mappings['eventBooks']![row['eventBookId']];
          mapped['relatedRecordId'] =
              mappings['gifts']![row['relatedRecordId']];
        }
        if (_canonical(mapped) != _canonical(match)) {
          errors.add('${entry.key} 中 ID ${row['id']} 与本机同一对象的内容冲突，请先核对');
        }
      }
    }
    final knownNames = existingRows['guests']!.map((g) => g['name']).toSet();
    possible += additions['guests']!
        .where((g) => knownNames.contains(g['name']))
        .length;
    final rawEntries = input['attachments'] ?? <String, dynamic>{};
    if (rawEntries is! Map<String, dynamic>) {
      throw const FormatException('附件清单格式错误');
    }
    final refs = attachmentIds(gifts);
    for (final id in refs) {
      if (!rawEntries.containsKey(id)) errors.add('缺少凭证文件 $id');
    }
    if (errors.isEmpty) {
      try {
        merged = normalizeSnapshot(merged);
        assertClosedHistoryUnchanged(current, merged);
      } catch (error) {
        errors.add(error.toString());
      }
    }
    return BackupPlan(
      expectedDigest: snapshotDigest(current),
      currentSnapshot: current,
      mergedSnapshot: merged,
      attachmentEntries: rawEntries,
      newGuests: additions['guests']!.length,
      newBooks: additions['eventBooks']!.length,
      newGifts: additions['gifts']!.length,
      duplicates: duplicates,
      possibleDuplicates: possible,
      errors: List.unmodifiable(errors),
      exportDate: input['exportDate']?.toString(),
      sourceFormatVersion: input['version']?.toString(),
      legacyIdentityCount: legacyIdentityCount,
    );
  }
}

Set<String> attachmentIds(Iterable<Map<String, dynamic>> gifts) {
  final ids = <String>{};
  for (final gift in gifts) {
    final raw = gift['attachmentIds'] ?? '[]';
    final value = raw is String ? jsonDecode(raw) : raw;
    if (value is! List || value.any((id) => id is! String)) {
      throw const FormatException('凭证引用格式错误');
    }
    ids.addAll(value.cast<String>());
  }
  return ids;
}

String _canonical(dynamic value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:${_canonical(value[k])}').join(',')}}';
  }
  if (value is List) return '[${value.map(_canonical).join(',')}]';
  return jsonEncode(value);
}
