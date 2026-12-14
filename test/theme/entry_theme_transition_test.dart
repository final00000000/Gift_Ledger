import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/ledger/entry_review.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/add_record/gift_link_picker.dart';
import 'package:gift_ledger/widgets/add_record/payment_method_field.dart';
import 'package:gift_ledger/widgets/ledger/entry_review_sheet.dart';
import 'package:gift_ledger/widgets/ledger/ledger_design.dart';

import 'theme_transition_harness.dart';

final _person = Guest(id: 1, name: '主题核对联系人', relationship: '朋友');
Gift _gift(int id, {String channel = 'cash', double amount = 800}) => Gift(
      id: id,
      guestId: 1,
      amount: amount,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026, 12, 5),
      eventBookId: 1,
      paymentMethod: channel,
    );

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);
  for (final width in [320.0, 390.0]) {
    testWidgets('回礼选择打开中切换主题保留关联 ${width.toInt()}', (tester) async {
      GiftLinkChoice? result;
      await mountThemedSurface(
          tester,
          (context) => TextButton(
              onPressed: () async => result = await showGiftLinkPicker(
                    context,
                    name: _person.name,
                    candidates: [_gift(1), _gift(2, amount: 600)],
                    books: {
                      1: EventBook(
                          id: 1, name: '婚礼礼簿', type: '婚礼', date: DateTime(2026))
                    },
                  ),
              child: const Text('打开关联')),
          width: width);
      await tester.tap(find.text('打开关联'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('link-choice-2')));
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(GiftLinkPicker));
      for (final brightness in [Brightness.dark, Brightness.light]) {
        await changeSystemTheme(tester, brightness);
        expectSheetSurface(tester, brightness);
        expect(tester.state(find.byType(GiftLinkPicker)), same(state));
        final title = find.text('${_person.name}的往来');
        expect(tester.widget<Text>(title).style!.color,
            LedgerColors.of(tester.element(title)).ink);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('link-choice-2')),
                matching: find.byIcon(Icons.check_circle_rounded)),
            findsOneWidget);
      }
      await tester.tap(find.text('使用此关联'));
      await tester.pumpAndSettle();
      expect(result!.gift!.id, 2);
    }, timeout: const Timeout(Duration(seconds: 60)));

    testWidgets('重复核对切换主题保留跳过决定和渠道合计 ${width.toInt()}', (tester) async {
      List<GiftEntry>? result;
      final review = EntryReview(guard: const EntryWriteGuard(), existing: [
        _gift(1)
      ], entries: [
        GiftEntry(
            gift: _gift(2, channel: 'wechat'), guest: _person, lineNumber: 1),
        GiftEntry(
            gift: _gift(3, channel: 'alipay', amount: 600),
            guest: _person,
            lineNumber: 2),
      ]);
      await mountThemedSurface(
          tester,
          (context) => TextButton(
              onPressed: () async =>
                  result = await showEntryReview(context, review),
              child: const Text('打开核对')),
          width: width);
      await tester.tap(find.text('打开核对'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('跳过这笔'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('跳过这笔'));
      await tester.pumpAndSettle();
      expect(find.text('已跳过 1 行'), findsOneWidget,
          reason: '先确认跳过操作确实命中，再验证主题切换不会丢弃决定');
      final state = tester.state(find.byType(EntryReviewSheet));
      for (final brightness in [Brightness.dark, Brightness.light]) {
        await changeSystemTheme(tester, brightness);
        expectSheetSurface(tester, brightness);
        expect(tester.state(find.byType(EntryReviewSheet)), same(state));
        expect(find.text('已跳过 1 行'), findsOneWidget);
        expect(find.text('确认录入 1 笔'), findsOneWidget);
        final title = find.text('核对本次录入');
        expect(tester.widget<Text>(title).style!.color,
            LedgerColors.of(tester.element(title)).ink);
      }
      await tester.tap(find.text('确认录入 1 笔'));
      await tester.pumpAndSettle();
      expect(result!.single.gift.paymentMethod, 'alipay');
      expect(result!.single.gift.amount, 600);
    }, timeout: const Timeout(Duration(seconds: 60)));
  }

  for (final brightness in Brightness.values) {
    testWidgets('逐行渠道在 ${brightness.name} 下保留独立值并恢复默认', (tester) async {
      var selected = 'default';
      var batchDefault = 'cash';
      await mountThemedSurface(
          tester,
          (_) => StatefulBuilder(
              builder: (context, update) => Column(children: [
                    PaymentMethodField(
                        value: selected,
                        defaultValue: batchDefault,
                        cardSurface: true,
                        onChanged: (value) => update(() => selected = value)),
                    TextButton(
                        onPressed: () => update(() => batchDefault = 'bank'),
                        child: const Text('更改整批默认')),
                  ])),
          initial: brightness);
      await tester.tap(find.text('跟随默认 · 现金'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('微信').last);
      await tester.pumpAndSettle();
      expect(selected, 'wechat');
      await tester.tap(find.text('更改整批默认'));
      await tester.pumpAndSettle();
      expect(selected, 'wechat');
      await tester.tap(find.text('微信'));
      await tester.pumpAndSettle();
      await changeSystemTheme(tester,
          brightness == Brightness.dark ? Brightness.light : Brightness.dark);
      await tester.tap(find.text('跟随默认 · 银行转账').last);
      await tester.pumpAndSettle();
      expect(selected, 'default');
      expect(find.text('跟随默认 · 银行转账'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
