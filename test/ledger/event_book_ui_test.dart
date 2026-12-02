import 'package:flutter/material.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/event_book_detail_screen.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/event_book_card.dart';

class _BookStorage extends LedgerService {
  _BookStorage(this.book);
  final EventBook book;
  @override
  Future<EventBook?> loadBook(int id) async => book;
  @override
  Future<List<Guest>> loadContacts() async => [];
  @override
  Future<List<Gift>> loadBookGifts(int id) async => [];
}

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);
  final closed = EventBook(
      id: 1,
      name: '张三与李四的春日婚礼',
      type: '婚礼',
      date: DateTime(2026, 3, 1),
      isClosed: true,
      note: '家人到场，请妥善保存礼簿');

  testWidgets('封账卡片可见状态且不提供编辑删除菜单，锁态姓名备注遮挡', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: EventBookCard(
                eventBook: closed,
                giftCount: 20,
                onEdit: () {},
                onDelete: () {}))));
    expect(find.text('已封账'), findsOneWidget);
    expect(find.byType(AppMenuButton<String>), findsNothing);
    SecurityService().lock();
    await tester.pump();
    expect(find.text(closed.name), findsNothing);
    expect(find.text(closed.note!), findsNothing);
  });

  testWidgets('详情读取最新封账状态，320宽大字无溢出且不可录入', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => MediaQuery(
          data: const MediaQueryData(
              size: Size(320, 900), textScaler: TextScaler.linear(1.5)),
          child: child!),
      home: EventBookDetailScreen(
          eventBook: closed.copyWith(isClosed: false),
          service: _BookStorage(closed)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('已封账'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('查看核账 · 重新开启'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
