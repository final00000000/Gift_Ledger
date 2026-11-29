import '../storage_service.dart';
import '../../models/guest.dart';
import '../../models/gift.dart';
import '../../models/event_book.dart';
import '../database_service_native.dart'
    if (dart.library.js_interop) '../database_service_web_indexed.dart';

/// 领域操作统一入口，每次成功事务只发布一次数据变更通知。
class LedgerService {
  const LedgerService();
  Future<T> _write<T>(Future<T> operation) async {
    final result = await operation;
    StorageService().recordExternalChange();
    return result;
  }

  Future<List<Guest>> loadContacts() => nativeDb.getAllGuests();
  Future<int> saveContact(Guest guest) => _write(guest.id == null
      ? nativeDb.insertGuest(guest)
      : nativeDb.updateGuest(guest).then((count) {
          if (count != 1) throw StateError('联系人已不存在');
          return guest.id!;
        }));
  Future<void> mergeContacts(int sourceId, int targetId,
          {Guest? mergedContact,
          String? expectedSourceStableId,
          String? expectedTargetStableId}) =>
      _write(nativeDb.mergeContacts(sourceId, targetId,
          mergedContact: mergedContact,
          expectedSourceStableId: expectedSourceStableId,
          expectedTargetStableId: expectedTargetStableId));
  Future<List<EventBook>> loadBooks() => nativeDb.getAllEventBooks();
  Future<EventBook?> loadBook(int id) => nativeDb.getEventBookById(id);
  Future<Gift?> loadGift(int id) => nativeDb.getGiftById(id);
  Future<List<Gift>> loadGiftsByGuest(int id) => nativeDb.getGiftsByGuest(id);
  Future<List<Gift>> loadBookGifts(int id) => nativeDb.getGiftsByEventBook(id);
  Future<void> setBookClosed(int id, bool closed,
          {String? expectedBookDigest}) =>
      _write(nativeDb.setBookClosed(id, closed,
          expectedBookDigest: expectedBookDigest));
  Future<void> saveGiftPayment(int id, String method) =>
      _write(nativeDb.saveGiftPayment(id, method));
  Future<void> saveGiftAttachments(int id, List<String> ids,
          {List<String>? expectedIds}) =>
      _write(nativeDb.saveGiftAttachments(id, ids, expectedIds: expectedIds));
  Future<void> updateGiftWithGuest(Gift gift, Guest? guest) =>
      _write(nativeDb.updateGiftWithGuest(gift, guest));
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) =>
      _write(nativeDb.insertGiftEntries(gifts, guests));
  Future<Map<String, dynamic>> exportSnapshot() => nativeDb.exportSnapshot();
  Future<void> applyMergedSnapshot(
          String expectedDigest, Map<String, dynamic> snapshot) =>
      _write(nativeDb.applyMergedSnapshot(expectedDigest, snapshot));
  Future<void> restoreSnapshot(Map<String, dynamic> snapshot) =>
      _write(nativeDb.restoreSnapshot(snapshot));
}
