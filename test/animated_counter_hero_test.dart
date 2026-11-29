import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/widgets/animated_counter.dart';
import 'package:gift_ledger/widgets/hero_section.dart';

void main() {
  group('AnimatedCounter.formatAmount', () {
    test('处理整数、万级进位边界与负数', () {
      expect(AnimatedCounter.formatAmount(768), '768');
      expect(AnimatedCounter.formatAmount(9999.4), '9999');
      expect(AnimatedCounter.formatAmount(9999.6), '1.00w');
      expect(AnimatedCounter.formatAmount(10000), '1.00w');
      expect(AnimatedCounter.formatAmount(12345), '1.23w');
      expect(AnimatedCounter.formatAmount(1000000), '100.0w');
      expect(AnimatedCounter.formatAmount(-15000), '-1.50w');
    });
  });

  group('AnimatedCounter 无障碍与动画稳定性', () {
    testWidgets('系统关闭动画时直接渲染最终金额', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: AnimatedCounter(
                value: 520,
                prefix: '¥',
              ),
            ),
          ),
        ),
      );

      expect(find.text('¥520'), findsOneWidget);
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    });

    testWidgets('默认平滑动效不产生过冲负值', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AnimatedCounter(
              value: 1000,
              prefix: '¥',
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 350));
      final textWidget = tester.widget<Text>(find.byType(Text));
      expect(textWidget.data, isNot(contains('-')));

      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('¥1000'), findsOneWidget);
    });
  });

  group('HeroSection UI 与隐私一致性', () {
    testWidgets('锁定时统一隐藏收支与净收支且不泄露正负号', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: HeroSection(
              totalReceived: 520,
              totalSent: 1314,
              isUnlocked: false,
            ),
          ),
        ),
      );

      expect(find.byType(AnimatedCounter), findsNothing);
      expect(find.text('¥****'), findsNWidgets(3));
      expect(find.textContaining('520'), findsNothing);
      expect(find.textContaining('1314'), findsNothing);
      expect(find.textContaining('-¥'), findsNothing);
      expect(find.textContaining('+¥'), findsNothing);
    });

    testWidgets('解锁后正确展示收礼、送礼及负净收支，且卡片可点击', (tester) async {
      var receivedTapped = false;
      var sentTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HeroSection(
              totalReceived: 520,
              totalSent: 1314,
              isUnlocked: true,
              onReceivedTap: () => receivedTapped = true,
              onSentTap: () => sentTapped = true,
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('¥520'), findsOneWidget);
      expect(find.text('¥1314'), findsOneWidget);
      expect(find.text('-¥794'), findsOneWidget);

      await tester.tap(find.text('收礼总额'));
      await tester.tap(find.text('送礼总额'));
      expect(receivedTapped, isTrue);
      expect(sentTapped, isTrue);
    });
  });
}
