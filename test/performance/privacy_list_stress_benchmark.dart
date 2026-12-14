import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/models/ledger/gift_list_page.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/record_list_computation_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/records/record_summary_card.dart';

import '../../tool/performance/benchmark_fixtures.dart';
import 'benchmark_measurements.dart';

class CountingRecordStorage
    implements RecordListStorage, PagedRecordListStorage {
  CountingRecordStorage(this.fixture);

  final BenchmarkFixture fixture;
  int giftReads = 0;
  int guestReads = 0;
  int pageReads = 0;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  Future<List<Gift>> getAllGifts() async {
    giftReads++;
    return fixture.gifts;
  }

  @override
  Future<List<Guest>> getAllGuests() async {
    guestReads++;
    return fixture.guests;
  }

  @override
  Future<GiftListPage> getGiftPage(GiftListQuery query) async {
    pageReads++;
    final snapshot = const RecordListComputationService().buildSnapshot(
      gifts: fixture.gifts,
      guests: fixture.guests,
      isReceived: query.isReceived,
      selectedCategory: query.category ?? 'all',
      searchQuery: query.searchQuery,
    );
    final start = query.offset.clamp(0, snapshot.filteredCount);
    final end = (start + query.limit).clamp(start, snapshot.filteredCount);
    final gifts = snapshot.filteredGifts.sublist(start, end);
    return GiftListPage(
      query: query,
      gifts: gifts,
      guests: {
        for (final id in gifts.map((gift) => gift.guestId).toSet())
          if (snapshot.guestMap[id] case final guest?) id: guest,
      },
      totalCount: query.includeSummary ? snapshot.filteredCount : 0,
      totalAmount: query.includeSummary ? snapshot.filteredTotalAmount : 0,
    );
  }

  @override
  Future<int> deleteGift(int id) async => throw UnsupportedError('压测禁止修改数据');
}

void main() {
  for (final size in [1000, 10000, 50000]) {
    testWidgets('隐私切换与列表惰性构建：$size 条', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final security = SecurityService();
      final originalUnlocked = security.isUnlocked.value;
      addTearDown(() => security.isUnlocked.value = originalUnlocked);
      security.isUnlocked.value = true;
      final storage = CountingRecordStorage(BenchmarkFixture(size));
      final watch = Stopwatch()..start();
      await tester.pumpWidget(MaterialApp(
        home: RecordListScreen(storageService: storage),
      ));
      await tester.pumpAndSettle();
      watch.stop();
      final initialLoadMs = watch.elapsedMicroseconds / 1000;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      final cards = find.byType(RecordSummaryCard).evaluate().length;
      expect(cards, inExclusiveRange(0, 100));
      final metrics = await _measurePrivacyToggles(tester, security);
      expect(storage.giftReads, 0);
      expect(storage.guestReads, 0);
      expect(storage.pageReads, greaterThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
      emitBenchmark('privacy_list', size, {
        'initial_widget_load_once_ms': initialLoadMs,
        'resident_record_cards': cards,
        'gift_reads': storage.giftReads,
        'guest_reads': storage.guestReads,
        'paged_reads': storage.pageReads,
        ...metrics,
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }, timeout: const Timeout(Duration(seconds: 55)));
  }
}

Future<Map<String, Object>> _measurePrivacyToggles(
  WidgetTester tester,
  SecurityService security,
) async {
  var pageRebuilds = 0;
  var cardRebuilds = 0;
  final previousObserver = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    previousObserver?.call(element, builtOnce);
    if (element.widget is RecordListScreen) pageRebuilds++;
    if (element.widget is RecordSummaryCard) cardRebuilds++;
  };
  final samples = <int>[];
  try {
    for (var index = 0; index < 30; index++) {
      final watch = Stopwatch()..start();
      security.isUnlocked.value ? security.lock() : security.unlock();
      await tester.pump();
      watch.stop();
      samples.add(watch.elapsedMicroseconds);
      if (!security.isUnlocked.value) {
        expect(find.textContaining('压测联系人'), findsNothing);
      }
    }
  } finally {
    debugOnRebuildDirtyWidget = previousObserver;
  }
  expect(pageRebuilds, 0);
  return {
    'toggle_and_pump': BenchmarkMeasurement(null, samples).summary,
    'page_rebuilds_during_toggles': pageRebuilds,
    'card_rebuilds_during_toggles': cardRebuilds,
  };
}
