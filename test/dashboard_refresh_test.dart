import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_refresh.dart';
import 'package:gift_ledger/widgets/refresh/flow_refresh_indicator.dart';

const _timeout = Timeout(Duration(seconds: 55));

void main() {
  testWidgets('短列表未达到触发阈值就松手不会读取数据', (tester) async {
    var calls = 0;
    await _mount(tester, onRefresh: () async => calls++);
    final gesture = await _pull(tester, distance: 45);
    expect(calls, 0);
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    await gesture.up();
    await _settle(tester);
    expect(calls, 0);
    _expectIdle();
  }, timeout: _timeout);

  testWidgets('下拉达到阈值松手只触发一次，等待真实请求完成再收起', (tester) async {
    var calls = 0;
    var completion = Completer<void>();
    await _mount(tester, onRefresh: () {
      calls++;
      return completion.future;
    });
    final gesture = await _pull(tester);
    expect(calls, 0);
    await gesture.up();
    await _pumpTrigger(tester);
    expect(calls, 1);
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(find.text('原有记录保持可见'), findsOneWidget);
    await _refresh(tester);
    expect(calls, 1);
    completion.complete();
    await _settle(tester);
    _expectIdle();
    completion = Completer<void>();
    await _refresh(tester);
    expect(calls, 2);
    completion.complete();
    await _settle(tester);
  }, timeout: _timeout);

  testWidgets('失败只提示一次并保留内容，点击重试真正重新加载', (tester) async {
    var calls = 0;
    await _mount(tester, onRefresh: () async {
      calls++;
      if (calls == 1) throw StateError('读取失败');
    });
    await _refresh(tester);
    await _settle(tester);
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('原有记录保持可见'), findsOneWidget);
    await tester.tap(find.widgetWithText(SnackBarAction, '重试'));
    await _settle(tester);
    expect(calls, 2);
    expect(find.text('刷新失败，请重试'), findsNothing);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('同步抛错不会永久占用刷新请求', (tester) async {
    var calls = 0;
    await _mount(tester, onRefresh: () {
      calls++;
      if (calls == 1) throw StateError('同步读取失败');
      return Future<void>.value();
    });
    await _refresh(tester);
    await _settle(tester);
    await tester.tap(find.widgetWithText(SnackBarAction, '重试'));
    await _settle(tester);
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('刷新期间离开页面后完成或失败均不访问销毁状态', (tester) async {
    for (final fail in [false, true]) {
      final completion = Completer<void>();
      await _mount(tester, onRefresh: () => completion.future);
      await _refresh(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      if (fail) {
        completion.completeError(StateError('已离开'));
      } else {
        completion.complete();
      }
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }
  }, timeout: _timeout);

  testWidgets('减少动画仍可触发，加载期间没有持续动画帧', (tester) async {
    final completion = Completer<void>();
    await _mount(tester,
        onRefresh: () => completion.future, reduceMotion: true);
    await _refresh(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    expect(
        tester
            .widget<FlowRefreshIndicator>(find.byType(FlowRefreshIndicator))
            .reduceMotion,
        isTrue);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    completion.complete();
    await _settle(tester);
    expect(find.byType(FlowRefreshIndicator), findsNothing);
  }, timeout: _timeout);

  testWidgets('列表中段向下滑动和横向拖动不会误刷新', (tester) async {
    var calls = 0;
    await _mount(tester, onRefresh: () async => calls++, longList: true);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, 160));
    await _settle(tester);
    await tester.drag(find.byType(ListView), const Offset(160, 0));
    await _settle(tester);
    expect(calls, 0);
  }, timeout: _timeout);

  testWidgets('F5快捷键与触摸共用请求入口', (tester) async {
    var calls = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _mount(tester, onRefresh: () async => calls++, focus: focus);
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await _settle(tester);
    expect(calls, 1);
  }, timeout: _timeout);

  testWidgets('导航隐藏页的刷新失败不跨页提示，返回后可以再次刷新', (tester) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final key = GlobalKey<AppRefreshState>();
    final first = Completer<void>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<bool>(
        valueListenable: visible,
        builder: (context, active, child) => TickerMode(
          enabled: active,
          child: Scaffold(
              body: AppRefresh(
            key: key,
            onRefresh: () {
              calls++;
              return calls == 1 ? first.future : Future<void>.value();
            },
            child: ListView(
                physics: AppRefresh.physics, children: const [Text('保留页面内容')]),
          )),
        ),
      ),
    ));
    unawaited(key.currentState!.show());
    await _pumpTrigger(tester);
    expect(calls, 1);
    visible.value = false;
    await tester.pump();
    first.completeError(StateError('离开页面后失败'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('刷新失败，请重试'), findsNothing);
    await key.currentState!.show();
    expect(calls, 1, reason: '隐藏页不能被快捷键或旧重试入口触发');
    visible.value = true;
    await _settle(tester);
    unawaited(key.currentState!.show());
    await _settle(tester);
    expect(calls, 2);
    expect(find.text('刷新失败，请重试'), findsNothing);
    expect(find.text('保留页面内容'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('${theme.brightness.name}大字模式使用无圆盘的红金双轨动画', (tester) async {
      final completion = Completer<void>();
      await _mount(tester,
          onRefresh: () => completion.future, theme: theme, scale: 2);
      await _refresh(tester);
      final visual = find.byType(FlowRefreshIndicator);
      expect(visual, findsOneWidget);
      expect(tester.widget<FlowRefreshIndicator>(visual).phase,
          FlowRefreshPhase.loading);
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.descendant(of: visual, matching: find.byType(Material)),
          findsNothing);
      expect(
          tester.getSize(find.byKey(const ValueKey('flow-refresh-indicator'))),
          const Size(112, 36));
      expect(Theme.of(tester.element(visual)).brightness, theme.brightness);
      expect(find.text('正在刷新'), findsNothing);
      expect(find.text('已刷新'), findsNothing);
      expect(tester.takeException(), isNull);
      completion.complete();
      await _settle(tester);
    }, timeout: _timeout);
  }
}

Future<void> _mount(WidgetTester tester,
    {required RefreshCallback onRefresh,
    ThemeData? theme,
    bool reduceMotion = false,
    double scale = 1,
    bool longList = false,
    FocusNode? focus}) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
          size: const Size(390, 800),
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(scale)),
      child: Scaffold(
          body: AppRefresh(
        onRefresh: onRefresh,
        child: Focus(
            focusNode: focus,
            child: ListView(
              physics: AppRefresh.physics,
              children: [
                const SizedBox(height: 60, child: Text('原有记录保持可见')),
                if (longList) const SizedBox(height: 2400)
              ],
            )),
      )),
    ),
  ));
  await _settle(tester);
}

Future<TestGesture> _pull(WidgetTester tester, {double distance = 360}) async {
  final gesture = await tester.startGesture(const Offset(195, 160));
  await gesture.moveBy(const Offset(0, 20));
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(Offset(0, distance));
  await tester.pump(const Duration(milliseconds: 100));
  return gesture;
}

Future<void> _pumpTrigger(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Future<void> _refresh(WidgetTester tester) async {
  final gesture = await _pull(tester);
  await gesture.up();
  await _pumpTrigger(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void _expectIdle() {
  expect(find.byType(FlowRefreshIndicator), findsNothing);
  expect(find.byType(RefreshProgressIndicator), findsNothing);
  expect(find.text('已刷新'), findsNothing);
  expect(find.text('下拉刷新'), findsNothing);
}
