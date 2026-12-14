import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_refresh.dart';
import 'package:gift_ledger/widgets/refresh/flow_refresh_indicator.dart';

const _timeout = Timeout(Duration(seconds: 55));
const _captureKey = ValueKey('motion-capture');
typedef _Visual = ({FlowRefreshPhase phase, bool reduced, int id});

void main() {
  testWidgets('首次直接成功仍绘制滑行汇合和描勾，结束仅通知一次', (tester) async {
    var completions = 0;
    final view = _view(FlowRefreshPhase.success);
    addTearDown(view.dispose);
    await _mountVisual(tester, view, () => completions++);
    final start = await _pixels(tester);
    await tester.pump(const Duration(milliseconds: 120));
    final sliding = await _pixels(tester);
    await tester.pump(const Duration(milliseconds: 200));
    final gathering = await _pixels(tester);
    expect(sliding, isNot(orderedEquals(start)), reason: '不能直接切成静态勾号');
    expect(gathering, isNot(orderedEquals(sliding)), reason: '收束阶段必须有实际画面变化');
    expect(completions, 0);
    await tester.pump(const Duration(milliseconds: 200));
    final completed = await _pixels(tester);
    expect(completed, isNot(orderedEquals(gathering)));
    expect(completions, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(completions, 1);
    expect(tester.binding.hasScheduledFrame, isFalse);
  }, timeout: _timeout);

  testWidgets('慢请求持续流动，完成过渡不会在第一帧直接替换图案', (tester) async {
    var completions = 0;
    final view = _view(FlowRefreshPhase.loading);
    addTearDown(view.dispose);
    await _mountVisual(tester, view, () => completions++);
    final initial = await _pixels(tester);
    await tester.pump(const Duration(milliseconds: 190));
    final moving = await _pixels(tester);
    expect(moving, isNot(orderedEquals(initial)));
    view.value = (phase: FlowRefreshPhase.success, reduced: false, id: 1);
    await tester.pump();
    final transitionStart = await _pixels(tester);
    expect(_difference(moving, transitionStart), lessThan(0.01),
        reason: '完成第一帧应延续当前节点位置，不突然变成勾');
    await tester.pump(const Duration(milliseconds: 250));
    expect(await _pixels(tester), isNot(orderedEquals(transitionStart)));
    expect(completions, 0);
    await tester.pump(FlowRefreshIndicator.completionDuration);
    expect(completions, 1);
  }, timeout: _timeout);

  testWidgets('同一帧连续快速完成按新周期重新收尾，旧周期不触发回调', (tester) async {
    var completions = 0;
    final view = _view(FlowRefreshPhase.success);
    addTearDown(view.dispose);
    await _mountVisual(tester, view, () => completions++);
    await tester.pump(const Duration(milliseconds: 200));
    view.value = (phase: FlowRefreshPhase.success, reduced: false, id: 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(completions, 0, reason: '旧完成时刻不能结束新一轮动画');
    await tester.pump(const Duration(milliseconds: 200));
    expect(completions, 1);
  }, timeout: _timeout);

  testWidgets('完成动画中开启减少动画立即静止并安全通知一次', (tester) async {
    var completions = 0;
    final view = _view(FlowRefreshPhase.success);
    addTearDown(view.dispose);
    await _mountVisual(tester, view, () => completions++);
    await tester.pump(const Duration(milliseconds: 120));
    view.value = (phase: FlowRefreshPhase.success, reduced: true, id: 1);
    await tester.pump();
    await tester.pump();
    expect(completions, 1);
    final still = await _pixels(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(await _pixels(tester), orderedEquals(still));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(completions, 1);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('完成动画未结束就离页，不通知已销毁的父组件', (tester) async {
    var completions = 0;
    final view = _view(FlowRefreshPhase.success);
    addTearDown(view.dispose);
    await _mountVisual(tester, view, () => completions++);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(completions, 0);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('快速读取立即完成业务Future，视觉收尾仍连续可见', (tester) async {
    final key = GlobalKey<AppRefreshState>();
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    await _mountRefresh(tester, key, active);
    var finished = false;
    unawaited(key.currentState!.show().then((_) => finished = true));
    await tester.pump();
    expect(finished, isTrue, reason: '不能为了展示动画延迟数据读取结果');
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget,
        reason: '不能沿用180ms定时器截断收尾');
    expect(find.text('保留记录'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(FlowRefreshIndicator), findsNothing);
  }, timeout: _timeout);

  testWidgets('收尾中再次立即刷新，旧回调不会提前收起新动画', (tester) async {
    final key = GlobalKey<AppRefreshState>();
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    var calls = 0;
    await _mountRefresh(tester, key, active, onRefresh: () async => calls++);
    unawaited(key.currentState!.show());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 220));
    unawaited(key.currentState!.show());
    await tester.pump();
    expect(calls, 2);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(FlowRefreshIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('成功期间隐藏标签后清除旧收尾，返回后可再次刷新', (tester) async {
    final key = GlobalKey<AppRefreshState>();
    final active = ValueNotifier(true);
    addTearDown(active.dispose);
    await _mountRefresh(tester, key, active);
    unawaited(key.currentState!.show());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    active.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byType(FlowRefreshIndicator), findsNothing);
    active.value = true;
    await tester.pumpAndSettle();
    expect(find.byType(FlowRefreshIndicator), findsNothing,
        reason: '返回标签不能重播已经完成的旧刷新');
    unawaited(key.currentState!.show());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('慢请求隐藏后返回恢复加载动画，读取完成后正常收尾', (tester) async {
    final key = GlobalKey<AppRefreshState>();
    final active = ValueNotifier(true);
    final pending = Completer<void>();
    var calls = 0;
    addTearDown(active.dispose);
    await _mountRefresh(tester, key, active, onRefresh: () {
      calls++;
      return pending.future;
    });
    unawaited(key.currentState!.show());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
        tester
            .widget<FlowRefreshIndicator>(find.byType(FlowRefreshIndicator))
            .phase,
        FlowRefreshPhase.loading);
    active.value = false;
    await tester.pump();
    await tester.pump();
    expect(find.byType(FlowRefreshIndicator), findsNothing);
    active.value = true;
    await tester.pump();
    await tester.pump(); // 帧后恢复 reveal 后，先启动动画的首个 tick。
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(FlowRefreshIndicator), findsOneWidget,
        reason: '未完成的读取恢复可见后必须有加载反馈');
    expect(
        tester
            .widget<FlowRefreshIndicator>(find.byType(FlowRefreshIndicator))
            .phase,
        FlowRefreshPhase.loading);
    expect(calls, 1, reason: '恢复显示不重复读取');
    pending.complete();
    await tester.pump();
    expect(
        tester
            .widget<FlowRefreshIndicator>(find.byType(FlowRefreshIndicator))
            .phase,
        FlowRefreshPhase.success);
    await tester.pumpAndSettle();
    expect(find.byType(FlowRefreshIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);
}

ValueNotifier<_Visual> _view(FlowRefreshPhase phase) =>
    ValueNotifier((phase: phase, reduced: false, id: 1));

Future<void> _mountVisual(WidgetTester tester, ValueNotifier<_Visual> view,
    VoidCallback completed) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: Scaffold(
      body: Center(
        child: RepaintBoundary(
          key: _captureKey,
          child: ValueListenableBuilder<_Visual>(
            valueListenable: view,
            builder: (context, value, _) => FlowRefreshIndicator(
              phase: value.phase,
              progress: 1,
              reduceMotion: value.reduced,
              animationId: value.id,
              onCompleted: completed,
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump();
}

Future<Uint8List> _pixels(WidgetTester tester) async {
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_captureKey));
  return (await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return Uint8List.fromList(bytes!.buffer.asUint8List());
  }))!;
}

double _difference(Uint8List left, Uint8List right) {
  var changed = 0;
  for (var i = 0; i < left.length; i++) {
    if ((left[i] - right[i]).abs() > 8) changed++;
  }
  return changed / left.length;
}

Future<void> _mountRefresh(WidgetTester tester, GlobalKey<AppRefreshState> key,
    ValueNotifier<bool> active,
    {RefreshCallback? onRefresh}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: ValueListenableBuilder<bool>(
      valueListenable: active,
      builder: (context, value, _) => TickerMode(
        enabled: value,
        child: Scaffold(
          body: AppRefresh(
            key: key,
            onRefresh: onRefresh ?? () async {},
            child: ListView(
              physics: AppRefresh.physics,
              children: const [Text('保留记录')],
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}
