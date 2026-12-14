import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/ledger/gift_list_page.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/records/record_summary_card.dart';

class FakeRecordListStorageService implements RecordListStorage {
  FakeRecordListStorageService({
    required this.gifts,
    required this.guests,
  });

  final List<Gift> gifts;
  final List<Guest> guests;
  final List<VoidCallback> _listeners = [];

  @override
  void addListener(VoidCallback listener) => _listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  @override
  Future<List<Gift>> getAllGifts() async => gifts;

  @override
  Future<List<Guest>> getAllGuests() async => guests;

  @override
  Future<int> deleteGift(int id) async => 1;
}

class PagedFakeRecordListStorageService extends FakeRecordListStorageService
    implements PagedRecordListStorage {
  PagedFakeRecordListStorageService({
    required super.gifts,
    required super.guests,
  });

  int pageReads = 0;
  int failedFollowUpReads = 0;

  @override
  Future<GiftListPage> getGiftPage(GiftListQuery query) async {
    pageReads++;
    if (query.offset > 0 && failedFollowUpReads > 0) {
      failedFollowUpReads--;
      throw StateError('模拟分页失败');
    }
    final guestMap = {for (final guest in guests) guest.id!: guest};
    final filtered = gifts.where((gift) {
      if (query.isReceived != null && gift.isReceived != query.isReceived) {
        return false;
      }
      if (query.category != null &&
          query.category != 'all' &&
          gift.eventType != query.category) {
        return false;
      }
      final search = query.searchQuery.toLowerCase();
      return search.isEmpty ||
          (guestMap[gift.guestId]?.name.toLowerCase().contains(search) ??
              false) ||
          (gift.note?.toLowerCase().contains(search) ?? false);
    }).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    final start = query.offset.clamp(0, filtered.length);
    final end = (start + query.limit).clamp(start, filtered.length);
    final page = filtered.sublist(start, end);
    return GiftListPage(
      query: query,
      gifts: page,
      guests: {
        for (final id in page.map((gift) => gift.guestId).toSet())
          if (guestMap[id] case final guest?) id: guest,
      },
      totalCount: query.includeSummary ? filtered.length : 0,
      totalAmount: query.includeSummary
          ? filtered.fold<double>(0, (sum, gift) => sum + gift.amount)
          : 0,
    );
  }
}

void main() {
  setUp(() => SecurityService().unlock());
  tearDown(() => SecurityService().lock());

  testWidgets('RecordListScreen 会通过真实页面接线展示备注摘要', (WidgetTester tester) async {
    final storage = FakeRecordListStorageService(
      gifts: [
        Gift(
          id: 1,
          guestId: 1,
          amount: 300,
          isReceived: true,
          eventType: EventTypes.wedding,
          date: DateTime(2026, 3, 24),
          note: '全部记录页的备注摘要',
        ),
      ],
      guests: [
        Guest(id: 1, name: '张三', relationship: '朋友'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RecordListScreen(storageService: storage),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('全部记录页的备注摘要'), findsOneWidget);
    expect(find.byType(RecordSummaryCard), findsOneWidget);
  });

  testWidgets('记录页首屏分页，滚动后按需载入下一页', (tester) async {
    final guests = [Guest(id: 1, name: '联系人', relationship: '朋友')];
    final storage = PagedFakeRecordListStorageService(
      gifts: List.generate(
        170,
        (index) => Gift(
          id: index + 1,
          guestId: 1,
          amount: 100,
          isReceived: true,
          eventType: EventTypes.wedding,
          date: DateTime(2026, 1, 1).add(Duration(minutes: index)),
          note: '第 ${index + 1} 条',
        ),
      ),
      guests: guests,
    );
    await tester.pumpWidget(MaterialApp(
      home: RecordListScreen(storageService: storage),
    ));
    await tester.pumpAndSettle();
    expect(storage.pageReads, 1);
    expect(find.text('170 笔记录'), findsOneWidget);

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
    await tester.pumpAndSettle();
    expect(storage.pageReads, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('后续分页失败显示重试入口，重试后继续加载', (tester) async {
    final storage = PagedFakeRecordListStorageService(
      gifts: List.generate(
        170,
        (index) => Gift(
          id: index + 1,
          guestId: 1,
          amount: 100,
          isReceived: true,
          eventType: EventTypes.wedding,
          date: DateTime(2026, 1, 1).add(Duration(minutes: index)),
        ),
      ),
      guests: [Guest(id: 1, name: '联系人', relationship: '朋友')],
    )..failedFollowUpReads = 1;

    await tester.pumpWidget(MaterialApp(
      home: RecordListScreen(storageService: storage),
    ));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
    await tester.pumpAndSettle();

    expect(storage.pageReads, 2);
    expect(find.text('载入失败，点击重试'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('载入失败，点击重试'));
    await tester.pumpAndSettle();

    expect(storage.pageReads, 3);
    expect(find.text('载入失败，点击重试'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
