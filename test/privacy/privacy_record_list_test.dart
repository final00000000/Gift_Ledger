import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/security_service.dart';

class CountingRecordStorage implements RecordListStorage {
  int giftReads = 0;
  int guestReads = 0;
  final listeners = <VoidCallback>[];

  @override
  void addListener(VoidCallback listener) => listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => listeners.remove(listener);

  @override
  Future<int> deleteGift(int id) async => 1;

  @override
  Future<List<Gift>> getAllGifts() async {
    giftReads++;
    return [
      Gift(
        id: 1,
        guestId: 1,
        amount: 768,
        isReceived: true,
        eventType: EventTypes.wedding,
        date: DateTime(2026, 3, 24),
        note: '隐私测试联系人收到768元',
      ),
    ];
  }

  @override
  Future<List<Guest>> getAllGuests() async {
    guestReads++;
    return [Guest(id: 1, name: '隐私测试联系人', relationship: '朋友')];
  }
}

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  testWidgets('真实记录页切换隐私只更新展示且不重新读取数据', (tester) async {
    final storage = CountingRecordStorage();
    await tester.pumpWidget(
      MaterialApp(home: RecordListScreen(storageService: storage)),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(storage.giftReads, 1);
    expect(storage.guestReads, 1);
    expect(find.textContaining('隐私测试联系人'), findsNothing);

    for (var i = 0; i < 10; i++) {
      security.unlock();
      await tester.pump();
      expect(find.text('隐私测试联系人'), findsOneWidget);
      security.lock();
      await tester.pump();
      expect(
        find.textContaining('隐私测试联系人', skipOffstage: false),
        findsNothing,
      );
      expect(find.textContaining('768', skipOffstage: false), findsNothing);
    }

    expect(storage.giftReads, 1);
    expect(storage.guestReads, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(storage.listeners, isEmpty);
  });
}
