import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/storage_service.dart';
import '../app_critical_flows_test.dart' as critical;
import '../pending_list_screen_test.dart' as pending;
import '../record_list_screen_test.dart' as records;
import '../ledger/contact_test_service.dart';

final refreshPerson = Guest(id: 1, name: '刷新保留联系人', relationship: '朋友');
Gift refreshGift({int id = 1, String note = '原有往来备注'}) => Gift(
    id: id,
    guestId: 1,
    amount: 300,
    isReceived: true,
    eventType: '婚礼',
    date: DateTime(2026, 3, 24),
    note: note);

class RefreshBooks extends ChangeNotifier implements StorageService {
  RefreshBooks(this.books);
  final List<EventBook> books;
  int reads = 0;
  bool fail = false;
  @override
  Future<List<EventBook>> getAllEventBooks() async {
    reads++;
    if (fail) throw StateError('模拟失败');
    return books;
  }

  @override
  Future<Map<int, int>> getEventBookGiftCounts(List<int> ids) async =>
      {for (final id in ids) id: 1};
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError('不写入');
}

class RefreshPending extends pending.FakePendingListStorageService {
  RefreshPending({bool populated = false})
      : super(
            unreturnedGifts: populated ? [refreshGift()] : [],
            pendingReceipts: populated ? [refreshGift(id: 2)] : [],
            guests: [refreshPerson]);
  int reads = 0;
  bool fail = false;
  Completer<List<Gift>>? next;
  @override
  Future<List<Gift>> getUnreturnedGifts() async {
    reads++;
    if (fail) throw StateError('模拟失败');
    if (next != null) return next!.future;
    return unreturnedGifts;
  }
}

class RefreshContacts extends ContactTestService {
  RefreshContacts() : super(contacts: [refreshPerson], gifts: [refreshGift()]);
  bool fail = false;
  @override
  Future<List<Guest>> loadContacts() async {
    if (fail) throw StateError('模拟失败');
    return super.loadContacts();
  }

  @override
  Future<List<Gift>> loadGiftsByGuest(int id) async {
    if (fail) throw StateError('模拟失败');
    return super.loadGiftsByGuest(id);
  }
}

class RefreshRecords extends records.FakeRecordListStorageService {
  RefreshRecords() : super(gifts: [refreshGift()], guests: [refreshPerson]);
  int reads = 0;
  bool fail = false;
  Completer<List<Gift>>? next;
  @override
  Future<List<Gift>> getAllGifts() async {
    reads++;
    if (fail) throw StateError('模拟失败');
    if (next != null) return next!.future;
    return gifts;
  }
}

class RefreshStatistics extends critical.FakeStatisticsStorageService {
  RefreshStatistics() : super(gifts: [refreshGift()], guests: [refreshPerson]);
  bool fail = false;
  int reads = 0;
  @override
  Future<List<Gift>> getAllGifts() async {
    reads++;
    if (fail) throw StateError('模拟失败');
    return gifts;
  }
}
