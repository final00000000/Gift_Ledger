import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/ledger/paste_preview.dart';
import 'package:gift_ledger/screens/paste_import_screen.dart';
import 'package:gift_ledger/services/security_service.dart';

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('解析只预览，显式处理重复后只提交一次', (tester) async {
    List<PasteRecord>? saved;
    var calls = 0;
    final save = Completer<void>();
    await _open(tester, onSubmit: (records) async {
      calls++;
      saved = records;
      await save.future;
    });
    await _parse(tester, '张三 500\n张三 500');
    expect(calls, 0);
    expect(_confirmButton(tester).onPressed, isNull);
    await _reveal(tester, find.text('确认保留'));
    await tester.tap(find.text('确认保留'));
    await tester.pump();
    await tester.tap(find.text('确认录入 2 笔'));
    await tester.pump();
    expect(calls, 1);
    expect(saved!.length, 2);
    expect(find.text('正在录入，请稍候'), findsOneWidget);
    expect(_confirmButton(tester).onPressed, isNull);
    save.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('异常行可排除，保存失败保留核对结果', (tester) async {
    var calls = 0;
    await _open(tester, onSubmit: (_) async {
      calls++;
      throw StateError('测试失败');
    });
    await _parse(tester, '张三 500\n李四 abc');
    expect(_confirmButton(tester).onPressed, isNull);
    final badLine = find.byKey(const ValueKey('paste-line-2'));
    final exclude = find.descendant(of: badLine, matching: find.text('排除'));
    await _reveal(tester, exclude);
    await tester.tap(exclude);
    await tester.pump();
    await tester.tap(find.text('确认录入 1 笔'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('确认录入 1 笔'), findsOneWidget);
    expect(find.text('测试失败'), findsNothing);
  });

  testWidgets('窄屏大字名单录入不溢出，重锁遮住活动姓名和金额', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    try {
      await _open(tester, onSubmit: (_) async {}, scale: 1.5);
      await _parse(tester, '隐私联系人 888.50');
      SecurityService().lock();
      await tester.pump();
      expect(find.text('隐私联系人'), findsNothing);
      expect(find.text('¥888.50'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('隐私联系人|888.50')), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('修改异常行后重新校验并恢复可提交状态', (tester) async {
    await _open(tester, onSubmit: (_) async {});
    await _parse(tester, '张三 错误');
    expect(_confirmButton(tester).onPressed, isNull);
    await _reveal(tester, find.text('修改'));
    await tester.tap(find.text('修改'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('paste-line-editor')), '张三 500');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();
    expect(find.text('确认录入 1 笔'), findsOneWidget);
    expect(_confirmButton(tester).onPressed, isNotNull);
    expect(find.text('修改第 1 行'), findsNothing);
  });
}

Future<void> _open(
  WidgetTester tester, {
  required Future<void> Function(List<PasteRecord>) onSubmit,
  double scale = 1,
}) async {
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MediaQuery(
      data:
          MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: PasteImportScreen(
      eventBook:
          EventBook(id: 1, name: '婚礼礼簿', type: '婚礼', date: DateTime(2026)),
      onSubmit: onSubmit,
    ),
  ));
}

Future<void> _parse(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('paste-source')), text);
  await tester.tap(find.text('核对名单'));
  await tester.pumpAndSettle();
}

FilledButton _confirmButton(WidgetTester tester) => tester.widget<FilledButton>(
      find.byWidgetPredicate((widget) => widget is FilledButton).last,
    );

Future<void> _reveal(WidgetTester tester, Finder target) async {
  // Sliver 行可能尚未创建；用真实滚动触发懒构建后再断言可点击。
  for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}
