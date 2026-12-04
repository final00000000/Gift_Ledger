import 'dart:convert';

import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../models/guest.dart';
import 'ledger_snapshot.dart';

class GiftEntry {
  const GiftEntry(
      {required this.gift, required this.guest, required this.lineNumber});
  final Gift gift;
  final Guest guest;
  final int lineNumber;
}

/// 核对时的活动和关联记录版本，在实际写入的事务内再次检查。
class EntryWriteGuard {
  const EntryWriteGuard({this.books = const {}, this.records = const {}});
  final Map<int, String> books;
  final Map<int, Gift> records;

  void checkBook(int id, EventBook? book, List<Gift> gifts) {
    if (book == null ||
        book.isClosed ||
        bookReviewDigest(book, gifts) != books[id]) {
      throw StateError('活动记录或封账状态已变化，请重新核对');
    }
  }

  void checkRecord(int id, Gift? gift) {
    if (gift == null ||
        jsonEncode(gift.toMap()) != jsonEncode(records[id]!.toMap())) {
      throw StateError('所选往来已变化，请重新核对关联记录');
    }
  }
}

class EntryDuplicate {
  const EntryDuplicate(this.gift, {this.lineNumber});
  final Gift gift;
  final int? lineNumber;
}

class EntryReview {
  const EntryReview(
      {required this.entries, required this.existing, required this.guard});
  final List<GiftEntry> entries;
  final List<Gift> existing;
  final EntryWriteGuard guard;

  Map<int, List<EntryDuplicate>> duplicates(Set<int> excluded) {
    final index = <(int, String, bool, int), List<EntryDuplicate>>{};
    for (final gift in existing) {
      if (gift.eventBookId == null) continue;
      final key = (
        gift.eventBookId!,
        'id:${gift.guestId}',
        gift.isReceived,
        (gift.amount * 100).round()
      );
      final examples = index.putIfAbsent(key, () => []);
      if (examples.length < 5) examples.add(EntryDuplicate(gift));
    }
    final result = <int, List<EntryDuplicate>>{};
    for (var i = 0; i < entries.length; i++) {
      if (excluded.contains(i)) continue;
      final entry = entries[i];
      final gift = entry.gift;
      if (gift.eventBookId == null) continue;
      final identity = entry.guest.id != null
          ? 'id:${entry.guest.id}'
          : 'new:${entry.guest.stableId ?? 'row$i'}';
      final key = (
        gift.eventBookId!,
        identity,
        gift.isReceived,
        (gift.amount * 100).round()
      );
      final matches = (index[key] ?? const <EntryDuplicate>[])
          .where((match) => gift.id == null || match.gift.id != gift.id)
          .toList();
      if (matches.isNotEmpty) result[i] = matches;
      // 只保留少量对照记录，重复几千行时仍然线性扫描。
      final examples = index.putIfAbsent(key, () => []);
      if (examples.length < 5) {
        examples.add(EntryDuplicate(gift, lineNumber: entry.lineNumber));
      }
    }
    return result;
  }
}
