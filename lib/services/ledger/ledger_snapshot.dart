import 'dart:convert';
import 'package:crypto/crypto.dart';

import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../models/ledger/model_values.dart';

const ledgerCollections = ['guests', 'eventBooks', 'gifts'];

String snapshotDigest(Map<String, dynamic> snapshot) {
  final rowsByCollection = <String, List<Map<String, dynamic>>>{};
  for (final key in ledgerCollections) {
    rowsByCollection[key] = snapshotRows(snapshot, key)
      ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
  }
  final canonical = Map<String, dynamic>.from(rowsByCollection);
  final counters = snapshot['nextIds'];
  canonical['nextIds'] = {
    for (final key in ledgerCollections)
      key: _nextId(
          rowsByCollection[key]!, counters is Map ? counters[key] : null),
  };
  return sha256
      .convert(utf8.encode(jsonEncode(_canonical(canonical))))
      .toString();
}

dynamic _canonical(dynamic value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  return value;
}

List<Map<String, dynamic>> snapshotRows(
    Map<String, dynamic> snapshot, String key) {
  final rows = snapshot[key];
  if (rows is! List) throw FormatException('缺少数据集合：$key');
  return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
}

/// 规范化并校验整个提交，任何一条非法都禁止写入。
Map<String, dynamic> normalizeSnapshot(Map<String, dynamic> snapshot) {
  final guests = snapshotRows(snapshot, 'guests').map(Guest.fromMap).toList();
  final books =
      snapshotRows(snapshot, 'eventBooks').map(EventBook.fromMap).toList();
  final gifts = snapshotRows(snapshot, 'gifts').map(Gift.fromMap).toList();
  final result = <String, dynamic>{
    'version': 3,
    'guests': guests.map((g) => g.toMap()).toList(),
    'eventBooks': books.map((b) => b.toMap()).toList(),
    'gifts': gifts.map((g) => g.toMap()).toList(),
  };
  final counters = snapshot['nextIds'];
  if (counters != null && counters is! Map) {
    throw const FormatException('身份计数器格式错误');
  }
  result['nextIds'] = <String, int>{
    for (final key in ledgerCollections)
      key: _nextId(
          snapshotRows(result, key), counters is Map ? counters[key] : null),
  };
  for (final key in ledgerCollections) {
    final ids = <int>{};
    final identities = <String>{};
    for (final row in snapshotRows(result, key)) {
      final id = row['id'];
      final stableId = row['stableId'];
      if (id is! int || id <= 0 || !ids.add(id)) {
        throw FormatException('$key 存在无效或重复ID');
      }
      if (stableId is! String ||
          stableId.isEmpty ||
          !identities.add(stableId)) {
        throw FormatException('$key 存在无效或重复持久身份');
      }
    }
  }
  final guestIds = guests.map((g) => g.id).toSet();
  final bookIds = books.map((b) => b.id).toSet();
  final giftIds = gifts.map((g) => g.id).toSet();
  for (final guest in guests) {
    if (guest.name.trim().isEmpty) throw const FormatException('联系人姓名不能为空');
  }
  for (final book in books) {
    if (book.name.trim().isEmpty) throw const FormatException('活动名称不能为空');
  }
  for (final gift in gifts) {
    validateGift(gift);
    if (!guestIds.contains(gift.guestId) ||
        (gift.eventBookId != null && !bookIds.contains(gift.eventBookId)) ||
        (gift.relatedRecordId != null &&
            !giftIds.contains(gift.relatedRecordId)) ||
        gift.relatedRecordId == gift.id) {
      throw const FormatException('礼金记录引用的联系人、活动或关联记录不存在');
    }
  }
  return result;
}

int _nextId(List<Map<String, dynamic>> rows, dynamic previous) {
  if (previous != null && (previous is! int || previous < 1)) {
    throw const FormatException('身份计数器格式错误');
  }
  final minimum = rows.fold<int>(0, (value, row) {
        final id = row['id'];
        return id is int && id > value ? id : value;
      }) +
      1;
  return previous is int && previous > minimum ? previous : minimum;
}

void assertStableIdentity(String? expected, dynamic current) {
  if (expected != null && expected != current) {
    throw StateError('记录身份已变化，请重新打开后操作');
  }
}

void validateGift(Gift gift) {
  if (!gift.amount.isFinite ||
      gift.amount <= 0 ||
      gift.amount > 999999999.99 ||
      !PaymentMethods.isValid(gift.paymentMethod)) {
    throw const FormatException('金额或收款方式无效');
  }
  if (gift.attachmentIds.length > 6 ||
      gift.attachmentIds.toSet().length != gift.attachmentIds.length ||
      gift.attachmentIds
          .any((id) => !RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(id))) {
    throw const FormatException('附件标识格式无效');
  }
}

/// Returns whether an amount is exactly representable to the nearest cent.
/// Existing snapshots keep using [validateGift] without this stricter import rule.
bool hasCentPrecision(num amount) {
  final value = amount.toDouble();
  return value == (value * 100).roundToDouble() / 100;
}

/// 整体提交也不得借恢复入口修改已有封账历史。
void assertClosedHistoryUnchanged(
    Map<String, dynamic> before, Map<String, dynamic> after) {
  final books = snapshotRows(before, 'eventBooks');
  final closedIds =
      books.where((b) => b['isClosed'] == 1).map((b) => b['id']).toSet();
  if (closedIds.isEmpty) return;
  final priorGifts = snapshotRows(before, 'gifts')
      .where((g) => closedIds.contains(g['eventBookId']))
      .toList();
  final nextGifts = snapshotRows(after, 'gifts')
      .where((g) => closedIds.contains(g['eventBookId']))
      .toList();
  final guestIds = priorGifts.map((g) => g['guestId']).toSet();
  for (final key in ledgerCollections) {
    final oldRows = key == 'eventBooks'
        ? books.where((b) => closedIds.contains(b['id'])).toList()
        : key == 'gifts'
            ? priorGifts
            : snapshotRows(before, key)
                .where((g) => guestIds.contains(g['id']))
                .toList();
    final nextRows = key == 'eventBooks'
        ? snapshotRows(after, key)
            .where((b) => closedIds.contains(b['id']))
            .toList()
        : key == 'gifts'
            ? nextGifts
            : snapshotRows(after, key)
                .where((g) => guestIds.contains(g['id']))
                .toList();
    oldRows.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    nextRows.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    if (jsonEncode(_canonical(oldRows)) != jsonEncode(_canonical(nextRows))) {
      throw StateError('活动已封账，请先重新开启再修改关联数据');
    }
  }
}

String bookReviewDigest(EventBook book, List<Gift> gifts) {
  final rows = gifts.map((gift) => gift.toMap()).toList()
    ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
  return sha256
      .convert(utf8.encode(
          jsonEncode(_canonical({'book': book.toMap(), 'gifts': rows}))))
      .toString();
}
