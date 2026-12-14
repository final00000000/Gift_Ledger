import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:gift_ledger/widgets/ledger/ledger_design.dart';
import 'package:gift_ledger/widgets/reminder_composer.dart';

import 'theme_transition_harness.dart';

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);
  for (final brightness in Brightness.values) {
    testWidgets('统一弹窗在 ${brightness.name} 窄屏大字及切换中保留输入', (tester) async {
      final input = TextEditingController();
      addTearDown(input.dispose);
      var confirmed = false;
      await mountThemedSurface(
          tester,
          (context) => TextButton(
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AppDialog(
                        title: const Text('确认本次核对'),
                        content:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          TextField(controller: input),
                          Text(List.filled(15, '保留当前输入和核对结果。').join('\n')),
                        ]),
                        actions: [
                          FilledButton(
                              onPressed: () {
                                confirmed = true;
                                Navigator.pop(context);
                              },
                              child: const Text('完成核对'))
                        ],
                      )),
              child: const Text('打开')),
          initial: brightness);
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '主题切换草稿');
      FocusManager.instance.primaryFocus?.unfocus();
      final dialogState = tester.state(find.byType(AppDialog));
      for (final next in [Brightness.dark, Brightness.light]) {
        await changeSystemTheme(tester, next);
        expect(tester.state(find.byType(AppDialog)), same(dialogState));
        expect(input.text, '主题切换草稿');
        final dialog = find.byType(Dialog);
        expect(tester.widget<Dialog>(dialog).backgroundColor,
            LedgerColors.of(tester.element(dialog)).surface);
      }
      await tester.tap(find.text('完成核对'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    }, timeout: const Timeout(Duration(seconds: 60)));

    testWidgets('选择面板在 ${brightness.name} 下切换仍保留禁选和选中项', (tester) async {
      String? result;
      await mountThemedSurface(
          tester,
          (context) => TextButton(
              onPressed: () async => result = await showAppChoiceSheet<String>(
                      context: context,
                      title: '选择收付款渠道',
                      selected: 'cash',
                      choices: const [
                        AppChoice(value: 'cash', label: Text('现金')),
                        AppChoice(
                            value: 'bank', label: Text('停用渠道'), enabled: false),
                        AppChoice(value: 'wechat', label: Text('微信')),
                      ]),
              child: const Text('打开')),
          initial: brightness);
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      for (final next in [Brightness.dark, Brightness.light]) {
        await changeSystemTheme(tester, next);
        final title = find.text('选择收付款渠道');
        expect(tester.widget<Text>(title).style!.color,
            LedgerColors.of(tester.element(title)).ink);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        await tester.tap(find.text('停用渠道'));
        await tester.pumpAndSettle();
        expect(result, isNull);
        expect(find.byType(BottomSheet), findsOneWidget);
      }
      await tester.tap(find.text('微信'));
      await tester.pumpAndSettle();
      expect(result, 'wechat');
    }, timeout: const Timeout(Duration(seconds: 60)));

    testWidgets('提醒编辑器在 ${brightness.name} 切换后保留活动与复制内容', (tester) async {
      String? copied;
      await mountThemedSurface(
          tester,
          (context) => TextButton(
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ReminderComposer(
                        templates: const ['{对方}，关于{我的事件}，往来金额{金额}。'],
                        recipient: '林知秋',
                        eventType: '婚礼',
                        amount: 600,
                        initialFuzzyAmount: false,
                        onShare: (_, __) async => false,
                        onCopy: (text) async {
                          copied = text;
                          return true;
                        },
                      )),
              child: const Text('打开')),
          initial: brightness);
      await tester.tap(find.text('打开'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '我的乔迁');
      FocusManager.instance.primaryFocus?.unfocus();
      await changeSystemTheme(tester,
          brightness == Brightness.dark ? Brightness.light : Brightness.dark);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '我的乔迁');
      final dialog = find.byType(Dialog);
      expect(tester.widget<Dialog>(dialog).backgroundColor,
          LedgerColors.of(tester.element(dialog)).surface);
      await tester.tap(find.text('复制话术'));
      await tester.pumpAndSettle();
      expect(copied, contains('我的乔迁'));
      expect(copied, contains('林知秋'));
      expect(copied, contains('600'));
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
