import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/widgets/horizontal_quick_actions.dart';

void main() {
  const actions = <HorizontalActionItem>[
    HorizontalActionItem(
      title: '联系人',
      icon: Icons.people_outline_rounded,
      color: Colors.blue,
    ),
    HorizontalActionItem(
      title: '活动簿',
      icon: Icons.book_rounded,
      color: Colors.orange,
    ),
    HorizontalActionItem(
      title: '待处理',
      icon: Icons.pending_actions_rounded,
      color: Colors.green,
      badge: 7,
    ),
    HorizontalActionItem(
      title: '记录',
      icon: Icons.list_alt_rounded,
      color: Colors.purple,
    ),
  ];

  Future<void> pumpActions(WidgetTester tester, double width) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: const HorizontalQuickActions(items: actions),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('narrow layouts keep four actions in two balanced rows', (
    tester,
  ) async {
    for (final width in const [320.0, 375.0, 390.0, 500.0]) {
      await pumpActions(tester, width);

      final firstRowY = tester.getCenter(find.text('联系人')).dy;
      final secondFirstRowY = tester.getCenter(find.text('活动簿')).dy;
      final secondRowY = tester.getCenter(find.text('待处理')).dy;
      final secondSecondRowY = tester.getCenter(find.text('记录')).dy;

      expect(firstRowY, closeTo(secondFirstRowY, 0.1));
      expect(secondRowY, closeTo(secondSecondRowY, 0.1));
      expect(secondRowY, greaterThan(firstRowY));
      expect(tester.takeException(), isNull);
    }

    final contactButton = find.ancestor(
      of: find.text('联系人'),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(contactButton).height, greaterThanOrEqualTo(44));
  });

  testWidgets('wide layouts keep all actions on one row', (tester) async {
    for (final width in const [552.0, 600.0]) {
      await pumpActions(tester, width);

      final rowY = tester.getCenter(find.text('联系人')).dy;
      for (final title in const ['活动簿', '待处理', '记录']) {
        expect(tester.getCenter(find.text(title)).dy, closeTo(rowY, 0.1));
      }
      expect(tester.takeException(), isNull);
    }
  });
}
