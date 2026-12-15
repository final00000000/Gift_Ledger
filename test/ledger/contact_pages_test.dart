import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/contacts_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/contacts/contact_editor.dart';

import 'contact_test_service.dart';

void main() {
  final security = SecurityService();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    security.unlock();
  });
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

  testWidgets('联系人删除确认、封账拦截和失败恢复', (tester) async {
    _setContactTestView(tester);
    final contacts = [
      Guest(id: 8, name: '张三', relationship: '朋友'),
      Guest(id: 9, name: '李四', relationship: '同事'),
      Guest(id: 10, name: '王五', relationship: '亲戚'),
      Guest(id: 11, name: '赵六', relationship: '朋友'),
    ];
    final gifts = [
      Gift(
          id: 1,
          guestId: 8,
          amount: 200,
          isReceived: true,
          eventType: '婚礼',
          date: DateTime(2026, 1, 2)),
      Gift(
          id: 2,
          guestId: 9,
          amount: 300,
          isReceived: false,
          eventType: '生日',
          date: DateTime(2026, 2, 3)),
      Gift(
          id: 3,
          guestId: 10,
          amount: 400,
          isReceived: true,
          eventType: '婚礼',
          eventBookId: 4,
          date: DateTime(2026, 3, 4)),
    ];
    final service = ContactTestService(
      contacts: contacts,
      gifts: gifts,
      books: [
        EventBook(
            id: 4,
            name: '已封账婚礼',
            type: '婚礼',
            date: DateTime(2026),
            isClosed: true),
      ],
    );
    await tester
        .pumpWidget(MaterialApp(home: ContactsScreen(service: service)));
    await tester.pumpAndSettle();

    await _openDeleteDialog(tester, '张三');
    expect(find.textContaining('1 笔往来记录也会一并删除'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(service.deleteCalls, 0);
    expect(service.contacts, contains(contacts[0]));
    expect(service.gifts, contains(gifts[0]));
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _openDeleteDialog(tester, '李四');
    expect(find.textContaining('1 笔往来记录也会一并删除'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-contact-delete')));
    await tester.pumpAndSettle();
    expect(service.deleteCalls, 1);
    expect(service.contacts, isNot(contains(contacts[1])));
    expect(service.gifts, isNot(contains(gifts[1])));
    expect(find.text('李四'), findsNothing);
    expect(find.text('张三'), findsOneWidget);

    await _openDeleteDialog(tester, '王五');
    expect(find.text('暂时无法删除'), findsOneWidget);
    expect(find.textContaining('已封账婚礼'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(service.deleteCalls, 1);
    expect(service.contacts, contains(contacts[2]));
    await tester.pageBack();
    await tester.pumpAndSettle();

    service.failDelete = true;
    await _openDeleteDialog(tester, '赵六');
    expect(find.textContaining('该联系人没有往来记录'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-contact-delete')));
    await tester.pumpAndSettle();

    expect(service.deleteCalls, 2);
    expect(service.contacts, contains(contacts[3]));
    expect(find.textContaining('删除失败，数据未更改'), findsOneWidget);
    expect(find.text('往来档案'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Finder _field(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label);

Future<void> _openDeleteDialog(WidgetTester tester, String contactName) async {
  await tester.tap(find.text(contactName));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('整理联系人'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('删除联系人').first);
  await tester.pumpAndSettle();
}

void _setContactTestView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
