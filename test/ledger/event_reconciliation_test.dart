import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/screens/event_reconciliation_screen.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/events/reconciliation_values.dart';

final _book =
    EventBook(id: 1, name: '春日礼簿', type: '婚礼', date: DateTime(2026, 3, 1));
Gift _gift(int id, double amount,
        {bool received = true, String method = 'cash'}) =>
    Gift(
      id: id,
      guestId: 1,
      amount: amount,
      isReceived: received,
      eventBookId: 1,
      date: DateTime(2026, 3, 1),
      eventType: '婚礼',
      paymentMethod: method,
    );

class _ReviewService extends LedgerService {
  _ReviewService(this.gifts, {bool closed = false})
      : book = _book.copyWith(isClosed: closed);
  final List<Gift> gifts;
  EventBook book;
  int closeCalls = 0;
  String? digest;
  bool failClose = false;
  @override
  Future<EventBook?> loadBook(int id) async => book;
  @override
  Future<List<Gift>> loadBookGifts(int id) async => gifts;
  @override
  Future<void> setBookClosed(int id, bool closed,
      {String? expectedBookDigest}) async {
    if (failClose) throw StateError('记录已变更');
    closeCalls++;
    digest = expectedBookDigest;
    book = book.copyWith(isClosed: closed);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    await SecurityService().init();
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  test('核账按分累计，收入支出与渠道分离', () {
    final channels = groupReconciliation([
      _gift(1, .1),
      _gift(2, .2),
      _gift(3, .3, received: false),
      _gift(4, 200, method: 'unknown'),
    ]);
    expect(channels.first.method, 'unknown');
    expect(channels.singleWhere((c) => c.key == 'cash:in').amountCents, 30);
    expect(channels.singleWhere((c) => c.key == 'cash:out').amountCents, 30);
    expect(parseReconciliationCents('0.30'), 30);
    expect(parseReconciliationCents('0.301'), isNull);
    expect(parseReconciliationCents('-1'), isNull);
    expect(parseReconciliationCents('NaN'), isNull);
  });

  testWidgets('填写准确实盘金额才能封账，提交携带核账摘要', (tester) async {
    final service = _ReviewService([_gift(1, 100)]);
    await tester.pumpWidget(MaterialApp(
        home: EventReconciliationScreen(eventBook: _book, service: service)));
    await tester.pumpAndSettle();
    final button = find.ancestor(
        of: find.text('核对完成，封账'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(
        find.byKey(const ValueKey('actual-cash:in')), '99.99');
    await tester.pump();
    expect(find.text('差额 ¥ -0.01'), findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('actual-cash:in')), '100');
    await tester.pump();
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认封账'));
    await tester.pumpAndSettle();
    expect(service.closeCalls, 1);
    expect(service.digest, isNotEmpty);
  });

  testWidgets('未分类记录禁止封账，窄屏大字不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _ReviewService([_gift(1, 100, method: 'unknown')]);
    await tester.pumpWidget(MaterialApp(
        builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
                size: Size(320, 900), textScaler: TextScaler.linear(1.5)),
            child: child!),
        home: EventReconciliationScreen(eventBook: _book, service: service)));
    await tester.pumpAndSettle();
    expect(find.textContaining('有未分类记录'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.ancestor(
                of: find.text('核对完成，封账'),
                matching:
                    find.byWidgetPredicate((widget) => widget is FilledButton)))
            .onPressed,
        isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('核账期间记录变动时保持页面并提示重新核对', (tester) async {
    final service = _ReviewService([_gift(1, 100)])..failClose = true;
    await tester.pumpWidget(MaterialApp(
        home: EventReconciliationScreen(eventBook: _book, service: service)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('actual-cash:in')), '100');
    await tester.pump();
    await tester.ensureVisible(find.text('核对完成，封账'));
    await tester.tap(find.text('核对完成，封账'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认封账'));
    await tester.pumpAndSettle();
    expect(service.closeCalls, 0);
    expect(find.textContaining('记录可能已变更'), findsOneWidget);
  });
}
