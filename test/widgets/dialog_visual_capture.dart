import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/template_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:gift_ledger/widgets/reminder_composer.dart';

// 手动运行截图，使用真实公共组件；不参与常规测试发现。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('DialogPreviewChinese')
      ..addFont(File('C:/Windows/Fonts/msyh.ttc')
          .readAsBytes()
          .then(ByteData.sublistView));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([font.load(), icons.load()]);
    SecurityService().unlock();
  });
  for (final width in [390.0, 320.0]) {
    testWidgets('弹窗截图 ${width.toInt()}', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      final theme = AppTheme.lightTheme;
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.copyWith(
              textTheme:
                  theme.textTheme.apply(fontFamily: 'DialogPreviewChinese'),
              primaryTextTheme: theme.primaryTextTheme
                  .apply(fontFamily: 'DialogPreviewChinese'),
              appBarTheme: theme.appBarTheme.copyWith(
                  titleTextStyle: theme.appBarTheme.titleTextStyle
                      ?.copyWith(fontFamily: 'DialogPreviewChinese'))),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(width == 320 ? 1.5 : 1)),
              child: child!),
          home: Builder(
              builder: (context) => Scaffold(
                    appBar: AppBar(title: const Text('随礼记')),
                    body: Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                      FilledButton(
                          onPressed: () => showAppChoiceSheet<String>(
                                  context: context,
                                  title: '选择事由',
                                  subtitle: '选择最贴近这笔人情的分类',
                                  selected: '婚礼',
                                  choices: [
                                    for (final item in [
                                      '婚礼',
                                      '满月',
                                      '乔迁',
                                      '生日',
                                      '升学',
                                      '过年',
                                      '其他'
                                    ])
                                      AppChoice(
                                          value: item,
                                          label: Text(item),
                                          icon: Icons.label_outline_rounded)
                                  ]),
                          child: const Text('分类')),
                      FilledButton(
                          onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => ReminderComposer(
                                  templates: TemplateService.defaultTemplates,
                                  recipient: '林知秋',
                                  eventType: '乔迁',
                                  amount: 800,
                                  initialFuzzyAmount: false,
                                  onCopy: (_) async => false,
                                  onShare: (_, __) async => false)),
                          child: const Text('提醒')),
                      FilledButton(
                          onPressed: () => showDialog<void>(
                              context: context,
                              builder: (context) => AppDialog(
                                      title: const Text('移除此凭证？'),
                                      content: const Text(
                                          '点击“保存凭证”后生效，原始图片和已有备份不会被删除。'),
                                      actions: [
                                        TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            child: const Text('取消')),
                                        FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            child: const Text('移除'))
                                      ])),
                          child: const Text('确认')),
                    ])),
                  )),
        ),
      ));
      await tester.pumpAndSettle();
      Future<void> capture(String name) async {
        expect(tester.takeException(), isNull);
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final output =
              File('build/dialog-preview/$name-${width.toInt()}.png');
          await output.parent.create(recursive: true);
          await output.writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      await tester.tap(find.text('分类'));
      await tester.pumpAndSettle();
      await capture('category');
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('提醒'));
      await tester.pumpAndSettle();
      await capture('reminder');
      await tester
          .tap(find.byKey(const ValueKey('reminder-template-selector')));
      await tester.pumpAndSettle();
      await capture('templates');
      await tester.tap(find.byTooltip('关闭').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认'));
      await tester.pumpAndSettle();
      await capture('confirmation');
    });
  }
}
