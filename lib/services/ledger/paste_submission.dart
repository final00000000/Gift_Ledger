import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../models/ledger/model_values.dart';
import '../../models/ledger/paste_preview.dart';
import 'ledger_service.dart';
import 'entry_review.dart';

typedef ResolvePasteContact = Future<Guest?> Function(
    PasteRecord row, List<Guest> candidates);

/// 先解析所有身份，全部确认后再一次性提交，取消与冲突都不留下半批记录。
Future<int> submitPasteRecords({
  required LedgerService service,
  required EventBook book,
  required List<PasteRecord> records,
  required ResolvePasteContact resolveContact,
  required bool Function() canSubmit,
  Future<List<GiftEntry>?> Function(EntryReview review)? reviewEntries,
  Map<int, (String, Guest)>? contactSelections,
}) async {
  if (records.isEmpty) throw StateError('没有可录入记录');
  final current = await service.loadBook(book.id!);
  if (current == null || current.isClosed) throw StateError('活动簿已封账或已不存在');
  final contacts = await service.loadContacts();
  final nameMap = <String, List<Guest>>{};
  for (final contact in contacts) {
    for (final name in {contact.name, ...contact.aliases}) {
      nameMap.putIfAbsent(name, () => []).add(contact);
    }
  }
  final guests = <Guest>[];
  for (final row in records) {
    final name = row.name;
    if (!canSubmit()) throw StateError('请先恢复显示再继续录入');
    final candidates = nameMap[name] ?? const <Guest>[];
    final cached = contactSelections?[row.lineNumber];
    final cachedGuest = cached?.$1 == name ? cached?.$2 : null;
    final existingCached = cachedGuest?.id == null
        ? null
        : contacts
            .where((guest) =>
                guest.id == cachedGuest!.id &&
                guest.stableId == cachedGuest.stableId)
            .firstOrNull;
    final selected = existingCached ??
        (cachedGuest?.id == null ? cachedGuest : null) ??
        (candidates.isEmpty
            ? Guest(
                name: name,
                relationship: RelationshipTypes.other,
                stableId: newStableId())
            : await resolveContact(row, candidates));
    if (selected == null) throw StateError('已取消联系人确认，名单尚未写入');
    final resolved = selected.id == null && selected.stableId == null
        ? selected.copyWith(stableId: newStableId())
        : selected;
    guests.add(resolved);
    contactSelections?[row.lineNumber] = (name, resolved);
    // 新建身份只进入下一行的候选，不能让同名后续行自动归属同一人。
    if (resolved.id == null &&
        !candidates.any((guest) => guest.stableId == resolved.stableId)) {
      nameMap.putIfAbsent(name, () => []).add(resolved);
    }
  }
  if (!canSubmit()) throw StateError('请先恢复显示再继续录入');
  final gifts = List<Gift>.generate(records.length, (index) {
    final row = records[index];
    return Gift(
      guestId: guests[index].id ?? 0,
      amount: row.amountCents / 100,
      isReceived: row.isReceived,
      eventType: current.type,
      eventBookId: current.id,
      date: current.date,
      paymentMethod: row.paymentMethod,
    );
  });
  final review = await service.reviewEntries([
    for (var i = 0; i < gifts.length; i++)
      GiftEntry(
          gift: gifts[i], guest: guests[i], lineNumber: records[i].lineNumber),
  ]);
  if (!canSubmit()) throw StateError('请先恢复显示再继续录入');
  if (reviewEntries == null && review.duplicates({}).isNotEmpty) {
    throw StateError('存在疑似重复记录，请先核对');
  }
  final accepted =
      reviewEntries == null ? review.entries : await reviewEntries(review);
  if (accepted == null) throw StateError('已返回修改，名单已保留');
  if (!canSubmit()) throw StateError('请先恢复显示再继续录入');
  if (accepted.isEmpty) return 0;
  return service.insertGiftEntries(accepted.map((entry) => entry.gift).toList(),
      accepted.map((entry) => entry.guest).toList(),
      guard: review.guard);
}
