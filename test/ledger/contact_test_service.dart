import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';

class ContactTestService extends LedgerService {
  ContactTestService(
      {required this.contacts, this.gifts = const [], this.books = const []});

  List<Guest> contacts;
  final List<Gift> gifts;
  final List<EventBook> books;
  Guest? savedContact;
  Guest? mergedContact;
  int contactReads = 0;
  int mergeCalls = 0;
  bool failMerge = false;

  @override
  Future<List<Guest>> loadContacts() async {
    contactReads++;
    return contacts;
  }

  @override
  Future<int> saveContact(Guest contact) async {
    savedContact = contact;
    return contact.id ?? 99;
  }

  @override
  Future<List<Gift>> loadGiftsByGuest(int guestId) async =>
      gifts.where((gift) => gift.guestId == guestId).toList();

  @override
  Future<List<EventBook>> loadBooks() async => books;

  @override
  Future<void> mergeContacts(int sourceId, int targetId,
      {Guest? mergedContact, String? expectedSourceStableId,
      String? expectedTargetStableId}) async {
    mergeCalls++;
    if (failMerge) throw StateError('模拟事务失败');
    this.mergedContact = mergedContact;
  }
}
