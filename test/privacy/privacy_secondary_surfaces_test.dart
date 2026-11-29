import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/charts/balance_bar_chart.dart';
import 'package:gift_ledger/widgets/event_book_card.dart';
import 'package:gift_ledger/widgets/privacy/privacy_detail_row.dart';

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  testWidgets('收支柱状图同时隐藏总额、收入及支出', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BalanceBarChart(received: 768, sent: 232),
        ),
      ),
    );
    const amounts = ['¥768', '¥232', '¥1000'];
    for (final amount in amounts) {
      expect(find.text(amount, skipOffstage: false), findsNothing);
    }

    security.unlock();
    await tester.pump();
    for (final amount in amounts) {
      expect(find.text(amount), findsOneWidget);
    }

    security.lock();
    await tester.pump();
    for (final amount in amounts) {
      expect(find.text(amount, skipOffstage: false), findsNothing);
    }
    expect(find.text('收支对比'), findsOneWidget);
  });

  testWidgets('活动卡隐藏可能包含姓名金额的活动名及备注', (tester) async {
    const name = '张三的婚宴';
    const note = '李四随礼768元';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EventBookCard(
            eventBook: EventBook(
              id: 1,
              name: name,
              type: '婚礼',
              date: DateTime(2026, 3, 24),
              note: note,
            ),
          ),
        ),
      ),
    );
    expect(find.text(name, skipOffstage: false), findsNothing);
    expect(find.text(note, skipOffstage: false), findsNothing);

    security.unlock();
    await tester.pump();
    expect(find.text(name), findsOneWidget);
    expect(find.text(note), findsOneWidget);

    security.lock();
    await tester.pump();
    expect(find.text(name, skipOffstage: false), findsNothing);
    expect(find.text(note, skipOffstage: false), findsNothing);
  });

  testWidgets('已打开的详情行重新锁定后隐藏敏感值并保留普通日期', (tester) async {
    security.unlock();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PrivacyDetailRow(label: '姓名', value: '张三', sensitive: true),
              PrivacyDetailRow(label: '金额', value: '¥768', sensitive: true),
              PrivacyDetailRow(label: '日期', value: '2026-03-24'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('张三'), findsOneWidget);
    expect(find.text('¥768'), findsOneWidget);

    security.lock();
    await tester.pump();
    expect(find.text('张三', skipOffstage: false), findsNothing);
    expect(find.text('¥768', skipOffstage: false), findsNothing);
    expect(find.text('2026-03-24'), findsOneWidget);
    expect(find.text('姓名'), findsOneWidget);
  });
}
