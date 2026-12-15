import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';

class ContactTestService extends LedgerService {
  ContactTestService(
      {required this.contacts, this.gifts = const [], this.books = const []});

  List<Guest> contacts;
  List<Gift> gifts;
  final List<EventBook> books;
  Guest? savedContact;
  Guest? mergedContact;
  int contactReads = 0;
  int mergeCalls = 0;
  bool failMerge = false;
  int deleteCalls = 0;
  bool failDelete = false;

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
  Future<void> deleteContact(int id) async {
    deleteCalls++;
    if (failDelete) throw StateError('模拟删除失败');
    contacts = contacts.where((contact) => contact.id != id).toList();
    gifts = gifts.where((gift) => gift.guestId != id).toList();
  }

  @override
  Future<List<Gift>> loadGiftsByGuest(int guestId) async =>
      gifts.where((gift) => gift.guestId == guestId).toList();

  @override
  Future<List<EventBook>> loadBooks() async => books;

  @override
  Future<void> mergeContacts(int sourceId, int targetId,
      {Guest? mergedContact,
      String? expectedSourceStableId,
      String? expectedTargetStableId}) async {
    mergeCalls++;
    if (failMerge) throw StateError('模拟事务失败');
    this.mergedContact = mergedContact;
  }
}
