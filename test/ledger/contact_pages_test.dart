import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/contacts_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/contacts/contact_editor.dart';

import 'contact_test_service.dart';

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);

  testWidgets('别名搜索保留同名身份，隐私切换不重查联系人', (tester) async {
    final service = ContactTestService(contacts: [
      Guest(id: 1, name: '张三', relationship: '亲戚', aliases: ['大舅']),
      Guest(id: 2, name: '张三', relationship: '同事', aliases: ['老张']),
    ]);
    await tester
        .pumpWidget(MaterialApp(home: ContactsScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('张三'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), '大舅');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('张三'), findsOneWidget);
    expect(find.textContaining('编号 1'), findsOneWidget);
    security.lock();
    await tester.pump();
    expect(find.text('张三'), findsNothing);
    expect(find.textContaining('大舅'), findsNothing);
    security.unlock();
    await tester.pump();
    expect(find.text('张三'), findsOneWidget);
    expect(service.contactReads, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('联系人编辑保留身份，清空电话备注并整理别名', (tester) async {
    final contact = Guest(
        id: 7,
        stableId: 'person-7',
        name: '张三',
        relationship: '朋友',
        phone: '123',
        note: '旧备注');
    final service = ContactTestService(contacts: [contact]);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showContactEditor(context,
                        service: service, contact: contact),
                    child: const Text('打开'))))));
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('别名 / 称呼'), '老张、老张，张三');
    await tester.enterText(_field('联系方式（选填）'), '');
    await tester.enterText(_field('区别说明 / 备注'), '');
    await tester.ensureVisible(find.text('保存联系人'));
    await tester.tap(find.text('保存联系人'));
    await tester.pumpAndSettle();
    expect(service.savedContact?.id, 7);
    expect(service.savedContact?.stableId, 'person-7');
    expect(service.savedContact?.aliases, ['老张']);
    expect(service.savedContact?.phone, isNull);
    expect(service.savedContact?.note, isNull);
  });

  testWidgets('320宽和大字联系人列表不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = ContactTestService(contacts: [
      Guest(
          id: 1,
          name: '非常长的同名联系人姓名用于大字排版',
          relationship: '同事',
          aliases: ['项目组的老朋友'],
          note: '非常长的备注用于区分不同的人')
    ]);
    await tester.pumpWidget(MaterialApp(
        builder: (_, child) => MediaQuery(
            data: MediaQueryData.fromView(tester.view)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!),
        home: ContactsScreen(service: service)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Finder _field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label);
