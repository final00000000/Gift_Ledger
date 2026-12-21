import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/update_target.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/update/update_controller.dart';
import 'package:gift_ledger/services/update/update_installer.dart';
import 'package:gift_ledger/widgets/update/update_prompt_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'update_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
  });

  testWidgets('勾选不再提示后提交回调结果为 true', (tester) async {
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.3.0',
      buildNumber: 13,
      notes: '修复若干问题并优化体验',
    );

    final controller = FakeUpdateController.available();
    UpdatePromptDialogResult? result;

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: controller,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<UpdatePromptDialogResult>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const UpdatePromptDialog(target: target),
                    );
                  },
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('这个版本不再提示'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('稍后'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.ignoreCurrentVersion, isTrue);
    expect(result!.action, UpdatePromptDialogAction.later);
  });

  testWidgets('仅在弹窗真正显示后触发 onShown 回调', (tester) async {
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.3.0',
      buildNumber: 13,
      notes: '修复若干问题并优化体验',
    );

    final controller = FakeUpdateController.available();
    var shownCount = 0;

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: controller,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => UpdatePromptDialog(
                        target: target,
                        onShown: () {
                          shownCount += 1;
                        },
                      ),
                    );
                  },
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(shownCount, 0);

    await tester.tap(find.text('open'));
    expect(shownCount, 0);

    await tester.pumpAndSettle();

    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('v1.3.0'), findsOneWidget);
    expect(find.textContaining('构建'), findsNothing);
    expect(shownCount, 1);
  });

  testWidgets('更新说明保留新增和修复要点并过滤 APK 发布信息', (tester) async {
    const notes = '''
# Release Notes - v1.5.0

## 随礼记 v1.5.0

2026-12-14 发布 · stable 通道 · Build 1050099

本次版本聚焦主题体验、刷新反馈和统计优化。

## 新增与优化

- 支持浅色、深色和跟随系统三种主题。
- 优化首页和多个列表的刷新反馈。
- 提升大账本统计性能。

## 修复

- 修复主题切换期间页面状态丢失。

## 发布产物

- Android APK 文件。
''';
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.5.0',
      notes: notes,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: FakeUpdateController(
          state: const UpdateState(
            status: UpdateStateStatus.available,
            target: target,
          ),
        ),
        child: const MaterialApp(
          home: Scaffold(body: UpdatePromptDialog(target: target)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('支持浅色、深色和跟随系统三种主题。'), findsOneWidget);
    expect(find.textContaining('修复主题切换期间页面状态丢失。'), findsOneWidget);
    expect(find.textContaining('本次版本聚焦主题体验'), findsNothing);
    expect(find.textContaining('新增与优化'), findsNothing);
    expect(find.textContaining('Android APK 文件'), findsNothing);
    expect(find.textContaining('发布产物'), findsNothing);
  });

  testWidgets('长更新说明不截断且可在不超屏弹窗内独立上下滑动', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const notes = '''
# Release Notes - v1.5.2

## 🎉 随礼记 v1.5.2

2026-12-16 发布 · stable 通道 · Build 1050299

本次小版本聚焦主题外观、开屏一致性和全 Tab 返回退出确认。

## ✨ 新增与优化

- 🎨 **主题外观**：主题模式选择改为更清晰的纵向选项布局，暗色主题统一为暖墨背景、朱红主色与金色点缀，并关闭 Material 3 surface tint。
- ✨ **两次返回退出**：首页、统计和设置 Tab 统一支持两次返回退出确认，首次返回显示提示，2 秒内再次返回才退出，切换 Tab 或超时后自动重置确认状态。
- ⚡ **镜像下载加速**：Release 安装包优先尝试多个镜像源下载并校验哈希，超时或校验失败自动平滑回退原始地址。

## 🐛 修复

- 🐛 **开屏一致性**：修复 Flutter 开屏文字字体回退问题，并统一 Android / iOS 原生启动图的品牌 Logo、显示尺寸与深浅色背景。
- 🐛 **Tab 返回提示**：修复统计和设置 Tab 首次返回直接退出、未显示提示的问题。
- 🐛 **末尾修复项完整保留**：修复多条更新说明摘要在窄屏下被省略号截断无法查看完整内容的问题。

## ✅ 验证

- 返回退出确认定向回归通过。

## 📦 发布产物

- Android ARM64：`gift_ledger-stable-android-v1.5.2-build1050299-arm64-v8a.apk`
''';
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.5.2',
      buildNumber: 1050299,
      notes: notes,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: FakeUpdateController(
          state: const UpdateState(
            status: UpdateStateStatus.available,
            target: target,
          ),
        ),
        child: const MaterialApp(
          home: Scaffold(body: UpdatePromptDialog(target: target)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cardRect = tester.getRect(
      find.byKey(const ValueKey('update-prompt-dialog-card')),
    );
    expect(cardRect.top, greaterThanOrEqualTo(0));
    expect(cardRect.bottom, lessThanOrEqualTo(640));
    expect(cardRect.height, lessThanOrEqualTo(640 * 0.82));
    expect(find.text('立即更新'), findsOneWidget);
    expect(find.text('稍后'), findsOneWidget);
    expect(find.text('这个版本不再提示'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final notesText = tester.widget<Text>(
      find.textContaining('主题外观'),
    );
    expect(notesText.maxLines, isNull);
    expect(notesText.overflow, isNull);
    expect(notesText.data, contains('末尾修复项完整保留'));
    expect(find.textContaining('Android ARM64'), findsNothing);

    final headerRectBefore = tester.getRect(find.text('发现新版本'));
    final installRectBefore = tester.getRect(find.text('立即更新'));
    final scrollFinder = find.byKey(const ValueKey('update-prompt-notes-scroll'));
    final scrollableFinder = find.descendant(
      of: scrollFinder,
      matching: find.byType(Scrollable),
    );
    final scrollableState = tester.state<ScrollableState>(scrollableFinder);
    expect(scrollableState.position.maxScrollExtent, greaterThan(0));
    expect(scrollableState.position.pixels, 0);

    await tester.drag(scrollFinder, const Offset(0, -120));
    await tester.pumpAndSettle();

    expect(scrollableState.position.pixels, greaterThan(0));
    expect(tester.getRect(find.text('发现新版本')), headerRectBefore);
    expect(tester.getRect(find.text('立即更新')), installRectBefore);
    expect(tester.takeException(), isNull);
  });

  testWidgets('超矮横屏视口下弹窗不超屏且不溢出', (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.5.2',
      buildNumber: 1050299,
      notes: '- 第一条更新内容\n- 第二条更新内容\n- 第三条更新内容\n- 第四条更新内容',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: FakeUpdateController(
          state: const UpdateState(
            status: UpdateStateStatus.available,
            target: target,
          ),
        ),
        child: const MaterialApp(
          home: Scaffold(body: UpdatePromptDialog(target: target)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cardRect = tester.getRect(
      find.byKey(const ValueKey('update-prompt-dialog-card')),
    );
    expect(cardRect.top, greaterThanOrEqualTo(0));
    expect(cardRect.bottom, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });

  testWidgets('下载中会展示进度文案并禁用主按钮', (tester) async {
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.3.0',
      buildNumber: 13,
      notes: '修复若干问题并优化体验',
    );

    final controller = FakeUpdateController(
      state: const UpdateState(
        status: UpdateStateStatus.downloading,
        target: target,
        showRedDot: true,
        downloadProgress: DownloadProgress(
          receivedBytes: 64,
          totalBytes: 128,
        ),
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: controller,
        child: const MaterialApp(
          home: Scaffold(
            body: UpdatePromptDialog(target: target),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('正在下载更新 50%'), findsOneWidget);
    expect(find.text('64 B / 128 B'), findsOneWidget);
    expect(find.text('下载中 50%'), findsOneWidget);
    expect(find.text('后台继续'), findsOneWidget);
    final downloadingButton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('下载中 50%'),
        matching:
            find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      ),
    );
    final backgroundButton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('后台继续'),
        matching:
            find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      ),
    );
    expect(downloadingButton.onPressed, isNull);
    expect(backgroundButton.onPressed, isNotNull);
  });

  testWidgets('下载中可关闭弹窗并继续后台继续', (tester) async {
    const target = UpdateTarget(
      channel: UpdateChannel.stable,
      platform: UpdatePlatform.android,
      version: '1.3.0',
      buildNumber: 13,
      notes: '修复若干问题并优化体验',
    );

    final controller = FakeUpdateController(
      state: const UpdateState(
        status: UpdateStateStatus.downloading,
        target: target,
        showRedDot: true,
        downloadProgress: DownloadProgress(
          receivedBytes: 64,
          totalBytes: 128,
        ),
      ),
    );
    UpdatePromptDialogResult? result;

    await tester.pumpWidget(
      ChangeNotifierProvider<UpdateController>.value(
        value: controller,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<UpdatePromptDialogResult>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const UpdatePromptDialog(target: target),
                    );
                  },
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('后台继续'), findsOneWidget);
    await tester.tap(find.text('后台继续'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.action, UpdatePromptDialogAction.later);
    expect(result!.ignoreCurrentVersion, isFalse);
  });
}
