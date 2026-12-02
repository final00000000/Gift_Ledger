import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/template_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:gift_ledger/widgets/reminder_composer.dart';

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  Future<void> mount(WidgetTester tester, WidgetBuilder dialog) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.6)),
          child: child!),
      home: Builder(
          builder: (context) => Scaffold(
              body: Center(
                  child: FilledButton(
                      onPressed: () =>
                          showDialog<void>(context: context, builder: dialog),
                      child: const Text('打开'))))),
    ));
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  testWidgets('长说明在窄屏大字下可滚动，确认按钮保持可点击', (tester) async {
    var confirmed = false;
    await mount(
        tester,
        (context) => AppDialog(
                title: const Text('确认核对并封账？'),
                content: Text(List.filled(30, '确认后，活动簿将进入只读状态。').join('\n')),
                actions: [
                  FilledButton(
                      onPressed: () {
                        confirmed = true;
                        Navigator.pop(context);
                      },
                      child: const Text('确认封账'))
                ]));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('确认封账'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
  });

  testWidgets('模板为空仍可预览复制，320宽大字不溢出', (tester) async {
    String? copied;
    await mount(
        tester,
        (_) => ReminderComposer(
            templates: const [],
            recipient: '张三',
            eventType: '婚礼',
            amount: 500,
            initialFuzzyAmount: false,
            onShare: (_, __) async => false,
            onCopy: (value) async {
              copied = value;
              return true;
            }));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('复制话术'));
    await tester.pumpAndSettle();
    expect(copied, contains('张三'));
    expect(copied, isNot(contains('{对方}')));
    expect(find.byType(ReminderComposer), findsNothing);
  });

  testWidgets('模板选择展示风格和预览，取消分享保留编辑内容', (tester) async {
    Rect? anchor;
    await mount(
        tester,
        (_) => ReminderComposer(
            templates: TemplateService.defaultTemplates,
            recipient: '张三',
            eventType: '婚礼',
            amount: 500,
            initialFuzzyAmount: false,
            onShare: (_, origin) async {
              anchor = origin;
              return false;
            },
            onCopy: (_) async => false));
    await tester.tap(find.byKey(const ValueKey('reminder-template-selector')));
    await tester.pumpAndSettle();
    expect(find.text('选择话术风格'), findsOneWidget);
    expect(find.text(TemplateService.defaultTemplates[1]), findsOneWidget);
    await tester.tap(find.text('轻松朋友'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('分享'));
    await tester.pumpAndSettle();
    expect(anchor, isNotNull);
    expect(anchor!.width, greaterThan(0));
    expect(find.byType(ReminderComposer), findsOneWidget);
    expect(find.text('轻松朋友'), findsOneWidget);
  });

  testWidgets('自定义选择面板可关闭、滚动并返回选择', (tester) async {
    String? result;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
            builder: (context) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await showAppChoiceSheet<String>(
                          context: context,
                          title: '选择分类',
                          selected: '婚礼',
                          choices: [
                            for (var i = 0; i < 20; i++)
                              AppChoice(value: '$i', label: Text('分类 $i'))
                          ]);
                    },
                    child: const Text('分类'))))));
    await tester.tap(find.text('分类'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('分类 19'), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('分类 19'));
    await tester.pumpAndSettle();
    expect(result, '19');
    expect(tester.takeException(), isNull);
  });

  testWidgets('提醒编辑过程中锁定隐藏活动草稿，解锁后保留', (tester) async {
    await mount(
        tester,
        (_) => ReminderComposer(
            templates: TemplateService.defaultTemplates,
            recipient: '张三',
            eventType: '婚礼',
            amount: 500,
            initialFuzzyAmount: false,
            onShare: (_, __) async => false,
            onCopy: (_) async => false));
    await tester.enterText(find.byType(TextField), '小林的婚礼');
    SecurityService().lock();
    await tester.pumpAndSettle();
    expect(find.text('小林的婚礼'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    SecurityService().unlock();
    await tester.pumpAndSettle();
    expect(find.text('小林的婚礼'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('底部选择面板在选项列表区域下滑可直接关闭', (tester) async {
    String? result = 'untouched';
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              result = await showAppChoiceSheet<String>(
                context: context,
                title: '选择事由',
                selected: '婚礼',
                choices: const [
                  AppChoice(value: '婚礼', label: Text('婚礼')),
                  AppChoice(value: '满月', label: Text('满月')),
                  AppChoice(value: '生日', label: Text('生日')),
                ],
              );
            },
            child: const Text('打开面板'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开面板'));
    await tester.pumpAndSettle();
    expect(find.text('满月'), findsOneWidget);

    await tester.drag(find.text('满月'), const Offset(0, 180));
    await tester.pumpAndSettle();

    expect(find.text('选择事由'), findsNothing);
    expect(result, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('居中弹窗在正文区域下滑可直接关闭', (tester) async {
    await mount(
      tester,
      (context) => AppDialog(
        title: const Text('提示'),
        content: const Text('这是可以通过下拉关闭的正文内容'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    expect(find.text('这是可以通过下拉关闭的正文内容'), findsOneWidget);

    await tester.drag(find.text('这是可以通过下拉关闭的正文内容'), const Offset(0, 180));
    await tester.pumpAndSettle();

    expect(find.text('这是可以通过下拉关闭的正文内容'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
