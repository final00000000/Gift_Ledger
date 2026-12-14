import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/timeline_list_item.dart';

void main() {
  setUp(() => SecurityService().unlock());
  tearDown(() => SecurityService().lock());

  for (final received in [true, false]) {
    testWidgets('${received ? '收礼' : '送礼'}记录切换深色后去除光晕并保持内容与操作', (tester) async {
      final mode = ValueNotifier(ThemeMode.light);
      addTearDown(mode.dispose);
      var taps = 0;
      await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
        valueListenable: mode,
        builder: (context, value, _) => MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: value,
          themeAnimationDuration: Duration.zero,
          home: Scaffold(
            body: TimelineListItem(
              enableAnimations: false,
              gift: Gift(
                id: 1,
                guestId: 1,
                amount: 200,
                isReceived: received,
                eventType: '婚礼',
                date: DateTime(2026, 12, 1),
                note: '保留这条记录的备注',
              ),
              guest: Guest(id: 1, name: '测试联系人', relationship: '朋友'),
              onTap: () => taps++,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(TimelineListItem));
      expect(_hasShadow(tester), isTrue, reason: '浅色保留原有卡片与时间点阴影');

      mode.value = ThemeMode.dark;
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(TimelineListItem)), same(state));
      expect(_hasShadow(tester), isFalse, reason: '深色记录及时间点不能再渲染扩散光晕');
      final palette = AppTheme.darkTheme.extension<AppColors>()!;
      final decorations = _decorations(tester).toList();
      final card = decorations.singleWhere((decoration) =>
          decoration.border != null &&
          decoration.borderRadius == BorderRadius.circular(16));
      expect(card.color, palette.surface);
      final border = (card.border! as Border).top.color;
      expect(border.withValues(alpha: 1), palette.border,
          reason: '深色卡片以中性边框分层，不使用收送强调色勾边');
      final accent = received ? palette.primary : palette.accent;
      final dot = decorations
          .singleWhere((decoration) => decoration.shape == BoxShape.circle);
      expect(dot.color, accent, reason: '取消光晕不应丢失时间点的收送语义');
      final amount = find.text('${received ? '+' : '-'}¥200');
      expect(tester.widget<Text>(amount).style?.color, accent);
      expect(find.text('保留这条记录的备注'), findsOneWidget);
      await tester.tap(find.text('测试联系人'));
      expect(taps, 1);

      mode.value = ThemeMode.light;
      await tester.pumpAndSettle();
      expect(_hasShadow(tester), isTrue);
      expect(find.text('测试联系人'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 55)));
  }
}

Iterable<BoxDecoration> _decorations(WidgetTester tester) => tester
    .widgetList<Container>(find.descendant(
      of: find.byType(TimelineListItem),
      matching: find.byType(Container),
    ))
    .map((container) => container.decoration)
    .whereType<BoxDecoration>();

bool _hasShadow(WidgetTester tester) => _decorations(tester).any((decoration) =>
    decoration.boxShadow?.any((shadow) => shadow.color.a > 0) ?? false);
