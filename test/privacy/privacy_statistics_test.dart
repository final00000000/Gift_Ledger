import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/insight_card.dart';
import 'package:gift_ledger/widgets/orbit_map.dart';

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  for (final value in ['¥768', '隐私测试联系人']) {
    testWidgets('统计洞察隐藏敏感值 $value', (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: InsightCard(
                insights: [
                  InsightData(
                    title: '往来统计',
                    value: value,
                    description: '历史记录分析',
                    icon: Icons.person,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.text(value, skipOffstage: false), findsNothing);
        expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(value))), findsNothing);
        security.unlock();
        await tester.pump();
        expect(find.text(value), findsOneWidget);
        security.lock();
        await tester.pump();
        expect(find.text(value, skipOffstage: false), findsNothing);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('轨道图隐藏联系人、金额及节点备注', (tester) async {
    const privateName = '隐私测试联系人';
    const privateNote = '隐私测试联系人收到768元';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrbitMap(
            category: EventTypes.wedding,
            gifts: [
              Gift(
                id: 1,
                guestId: 1,
                amount: 768,
                isReceived: true,
                eventType: EventTypes.wedding,
                date: DateTime(2026, 3, 24),
                note: privateNote,
              ),
            ],
            guestMap: {
              1: Guest(id: 1, name: privateName, relationship: '朋友'),
            },
            onClose: () {},
          ),
        ),
      ),
    );

    expect(find.textContaining(privateName, skipOffstage: false), findsNothing);
    expect(find.textContaining('768', skipOffstage: false), findsNothing);
    security.unlock();
    await tester.pump();
    expect(find.text(privateName), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining(privateNote), findsOneWidget);

    security.lock();
    await tester.pump();
    expect(find.textContaining(privateName, skipOffstage: false), findsNothing);
    expect(find.textContaining('768', skipOffstage: false), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
