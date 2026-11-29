import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/screens/paste_import_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/contacts/contact_editor.dart';

import 'contact_test_service.dart';

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);

  testWidgets('联系人弹窗在窄屏大字和键盘展开时可保存，关闭不写入', (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = ContactTestService(contacts: []);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!),
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () => showContactEditor(context, service: service),
                  child: const Text('添加联系人')))),
    ));
    await tester.tap(find.text('添加联系人'));
    await tester.pumpAndSettle();
    final name = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.labelText == '姓名');
    await tester.enterText(name, '未保存的联系人');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('保存联系人').hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(name).controller!.text, '未保存的联系人');
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(service.savedContact, isNull);
    expect(find.byType(ContactEditor), findsNothing);
  });

  testWidgets('窄屏大字输入名单时键盘不遮住主要操作，收起后保留输入', (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var writes = 0;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.5)),
        child: child!,
      ),
      home: PasteImportScreen(
        eventBook: EventBook(
            id: 1, name: '家人的婚礼礼簿', type: '婚礼', date: DateTime(2026, 10, 18)),
        onSubmit: (_) async {
          writes++;
        },
      ),
    ));
    await tester.pumpAndSettle();
    const draft = '林知秋 1000\n陈予安 800';
    final field = find.byKey(const ValueKey('paste-source'));
    await tester.enterText(field, draft);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('核对名单').hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, draft);
    expect(writes, 0);

    tester.view.resetViewInsets();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, draft);
    await tester.tap(find.text('核对名单'));
    await tester.pumpAndSettle();
    expect(find.text('确认录入 2 笔').hitTestable(), findsOneWidget);
    expect(writes, 0);
    expect(tester.takeException(), isNull);
  });
}
