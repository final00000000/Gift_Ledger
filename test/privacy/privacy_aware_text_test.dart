import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/animated_counter.dart';
import 'package:gift_ledger/widgets/privacy_aware_text.dart';

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  testWidgets('敏感文本在锁定首帧与重新锁定后不进入文本或语义树', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      const secret = '张三收礼 520 元';
      const spokenSecret = '联系人张三，收到五百二十元';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PrivacyAwareText(
              secret,
              mask: '联系人',
              semanticsLabel: spokenSecret,
            ),
          ),
        ),
      );

      expect(find.text(secret, skipOffstage: false), findsNothing);
      expect(find.bySemanticsLabel(RegExp('张三')), findsNothing);
      expect(find.text('联系人'), findsOneWidget);

      security.unlock();
      await tester.pump();
      expect(find.text(secret), findsOneWidget);
      expect(find.bySemanticsLabel(spokenSecret), findsOneWidget);

      security.lock();
      await tester.pump();
      expect(find.text(secret, skipOffstage: false), findsNothing);
      expect(find.bySemanticsLabel(RegExp('张三')), findsNothing);
      expect(find.text('联系人'), findsOneWidget);
      expect(find.byType(AnimatedCrossFade), findsNothing);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('解锁后的长姓名保留布局约束', (tester) async {
    security.unlock();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 80,
            child: PrivacyAwareText(
              '这是一个需要省略显示的长联系人姓名',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ),
    );

    final text = tester.widget<Text>(
      find.text('这是一个需要省略显示的长联系人姓名'),
    );
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(text.textAlign, TextAlign.right);
    expect(tester.takeException(), isNull);
  });

  testWidgets('金额锁定时不创建滚动数字或在重锁后残留动画', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: security.isUnlocked,
            builder: (context, isUnlocked, child) {
              return PrivacyAwareAnimatedCounter(
                value: 768,
                prefix: '¥',
                isUnlocked: isUnlocked,
              );
            },
          ),
        ),
      ),
    );

    expect(find.byType(AnimatedCounter), findsNothing);
    expect(find.text('****'), findsOneWidget);
    security.unlock();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('¥768'), findsOneWidget);

    security.lock();
    await tester.pump();
    expect(find.byType(AnimatedCounter), findsNothing);
    expect(find.text('¥768', skipOffstage: false), findsNothing);
    expect(find.text('****'), findsOneWidget);
  });
}
