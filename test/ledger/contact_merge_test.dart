import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/contacts/contact_merge_page.dart';

import 'contact_test_service.dart';

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);
  final source = Guest(id: 1, name: '张三', relationship: '朋友', aliases: ['老张']);
  final target =
      Guest(id: 2, stableId: 'retained', name: '张三', relationship: '朋友');

  testWidgets('合并失败保留预览、不先保存联系人字段', (tester) async {
    final service = ContactTestService(contacts: [source, target])
      ..failMerge = true;
    await tester.pumpWidget(
        MaterialApp(home: ContactMergePage(source: source, service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('confirm-contact-merge')).hitTestable(),
        findsOneWidget);
    await tester.tap(find.text('确认合并这 2 位联系人'));
    await tester.pumpAndSettle();
    expect(service.mergeCalls, 1);
    expect(service.savedContact, isNull);
    expect(find.text('确认合并这 2 位联系人'), findsOneWidget);
    expect(find.textContaining('操作未完成'), findsOneWidget);
    expect(find.byKey(const ValueKey('contact-merge-error')).hitTestable(),
        findsOneWidget);
  });

  testWidgets('涉及封账记录时展示原因并禁止合并', (tester) async {
    final book = EventBook(
        id: 3, name: '封账婚礼', type: '婚礼', date: DateTime(2026), isClosed: true);
    final service = ContactTestService(contacts: [
      source,
      target
    ], books: [
      book
    ], gifts: [
      Gift(
          id: 1,
          guestId: 1,
          amount: 500,
          isReceived: true,
          eventType: '婚礼',
          eventBookId: 3,
          date: DateTime(2026)),
    ]);
    await tester.pumpWidget(
        MaterialApp(home: ContactMergePage(source: source, service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(find.text('关联活动已封账，请先重新开启后再合并。'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('封账婚礼'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('confirm-contact-merge')));
    expect(button.onPressed, isNull);
    expect(service.mergeCalls, 0);
    expect(find.text('封账婚礼'), findsOneWidget);
  });

  testWidgets('冲突字段未选择时不允许合并', (tester) async {
    final other = target.copyWith(relationship: '同事', phone: '222');
    final service =
        ContactTestService(contacts: [source.copyWith(phone: '111'), other]);
    await tester.pumpWidget(MaterialApp(
        home: ContactMergePage(
            source: source.copyWith(phone: '111'), service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('张三'));
    await tester.pumpAndSettle();
    expect(find.text('请先选择存在差异的信息。'), findsOneWidget);
    final button = tester.widget<FilledButton>(
        find.byKey(const ValueKey('confirm-contact-merge')));
    expect(button.onPressed, isNull);
    expect(service.mergeCalls, 0);
  });
}
