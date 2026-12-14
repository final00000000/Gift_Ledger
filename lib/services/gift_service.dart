import '../models/gift.dart';
import '../models/ledger/gift_list_page.dart';
import '../models/guest.dart';
import 'database_service_native.dart'
    if (dart.library.js_interop) 'database_service_web_indexed.dart';

class GiftService {
  const GiftService();

  Future<int> insertGift(Gift gift) {
    return nativeDb.insertGift(gift);
  }

  Future<void> insertGiftsBatch(List<Gift> gifts) {
    return nativeDb.insertGiftsBatch(gifts);
  }

  /// 在同一个存储事务中新增联系人和礼金记录。
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) {
    return nativeDb.insertGiftEntries(gifts, guests);
  }

  Future<List<Gift>> getAllGifts() {
    return nativeDb.getAllGifts();
  }

  Future<GiftListPage> getGiftPage(GiftListQuery query) {
    return nativeDb.getGiftPage(query);
  }

  Future<List<Gift>> getGiftsByGuest(int guestId) {
    return nativeDb.getGiftsByGuest(guestId);
  }

  Future<List<Gift>> getGiftsByEventBook(int eventBookId) {
    return nativeDb.getGiftsByEventBook(eventBookId);
  }

  Future<List<Gift>> getRecentGifts({int limit = 10}) {
    return nativeDb.getRecentGifts(limit: limit);
  }

  Future<int> updateGift(Gift gift) {
    return nativeDb.updateGift(gift);
  }

  Future<int> deleteGift(int id) {
    return nativeDb.deleteGift(id);
  }

  Future<void> saveGiftWithGuest(Gift gift, Guest guest) {
    return nativeDb.saveGiftWithGuest(gift, guest);
  }
}
