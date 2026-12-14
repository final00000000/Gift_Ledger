import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_refresh.dart';
import 'package:gift_ledger/widgets/refresh/flow_refresh_indicator.dart';

const _timeout = Timeout(Duration(seconds: 55));

void main() {
  for (final height in [600.0, 1100.0]) {
    testWidgets('高度 $height 的触发距离和视觉进度保持一致', (tester) async {
      var calls = 0;
      final pending = Completer<void>();
      await _mount(tester, height: height, refresh: () {
        calls++;
        return pending.future;
      });
      final drag = await _start(tester);
      await drag.moveBy(const Offset(0, 45));
      await tester.pump();
      final before = _visual(tester).progress;
      expect(_visual(tester).phase, FlowRefreshPhase.pulling);
      await drag.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(_visual(tester).progress - before,
          closeTo(30 / AppRefresh.triggerDistance, 0.001));
      expect(_visual(tester).phase, FlowRefreshPhase.pulling);
      await drag.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(_visual(tester).phase, FlowRefreshPhase.armed);
      expect(_visual(tester).progress, greaterThanOrEqualTo(1));
      expect(calls, 0);
      await drag.up();
      await tester.pump();
      expect(calls, 1);
      pending.complete();
      await _finish(tester);
    }, timeout: _timeout);
  }

  testWidgets('拖动时双轨下移展开且业务列表没有重建', (tester) async {
    var builds = 0;
    await _mount(tester, refresh: () async {}, content: Builder(builder: (_) {
      builds++;
      return const SizedBox(height: 70, child: Text('原有内容'));
    }));
    final initialBuilds = builds;
    final original = tester.element(find.text('原有内容'));
    final originalTop = tester.getTopLeft(find.text('原有内容'));
    final drag = await _start(tester);
    await drag.moveBy(const Offset(0, 30));
    await tester.pump();
    final first = tester.getTopLeft(find.byType(FlowRefreshIndicator));
    final firstProgress = _visual(tester).progress;
    await drag.moveBy(const Offset(0, 35));
    await tester.pump();
    expect(tester.getTopLeft(find.byType(FlowRefreshIndicator)).dy,
        greaterThan(first.dy));
    expect(_visual(tester).progress, greaterThan(firstProgress));
    expect(builds, initialBuilds);
    expect(tester.element(find.text('原有内容')), same(original));
    expect(tester.getTopLeft(find.text('原有内容')), originalTop);
    expect(find.byType(RefreshIndicator), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await drag.up();
    await _finish(tester);
  }, timeout: _timeout);

  testWidgets('过阈值后回拉会取消待刷新，未松手不执行读取', (tester) async {
    var calls = 0;
    await _mount(tester, refresh: () async => calls++);
    final drag = await _start(tester);
    await drag.moveBy(const Offset(0, 120));
    await tester.pump();
    expect(_visual(tester).phase, FlowRefreshPhase.armed);
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 0);
    await drag.moveBy(const Offset(0, -80));
    await tester.pump();
    await drag.up();
    await _finish(tester);
    expect(calls, 0);
    expect(find.byType(FlowRefreshIndicator), findsNothing);
  }, timeout: _timeout);

  testWidgets('系统取消已达阈值的手势不执行刷新', (tester) async {
    var calls = 0;
    await _mount(tester, refresh: () async => calls++);
    final drag = await _start(tester);
    await drag.moveBy(const Offset(0, 120));
    await tester.pump();
    expect(_visual(tester).phase, FlowRefreshPhase.armed);
    await drag.cancel();
    await _finish(tester);
    expect(calls, 0);
  }, timeout: _timeout);

  testWidgets('单次手势只触觉一次，减少动画时不触觉', (tester) async {
    var haptics = 0;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics++;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    for (final reduced in [false, true]) {
      await _mount(tester, refresh: () async {}, reduced: reduced);
      final drag = await _start(tester);
      for (final distance in [120.0, 30.0, 30.0]) {
        await drag.moveBy(Offset(0, distance));
        await tester.pump();
      }
      await drag.up();
      await _finish(tester);
    }
    expect(haptics, 1);
  }, timeout: _timeout);

  testWidgets('成功装饰收尾不拖延业务Future，也不阻止新刷新', (tester) async {
    final key = GlobalKey<AppRefreshState>();
    final pending = Completer<void>();
    var calls = 0;
    await _mount(tester, refreshKey: key, refresh: () {
      calls++;
      return calls == 1 ? pending.future : Future<void>.value();
    });
    var done = false;
    unawaited(key.currentState!.show().then((_) => done = true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(_visual(tester).phase, FlowRefreshPhase.loading);
    pending.complete();
    await tester.pump();
    expect(done, isTrue);
    expect(_visual(tester).phase, FlowRefreshPhase.success);
    unawaited(key.currentState!.show());
    await tester.pump();
    expect(calls, 2);
    await _finish(tester);
    expect(find.byType(FlowRefreshIndicator), findsNothing);
  }, timeout: _timeout);
}

FlowRefreshIndicator _visual(WidgetTester tester) =>
    tester.widget(find.byType(FlowRefreshIndicator));

Future<void> _mount(WidgetTester tester,
    {required RefreshCallback refresh,
    double height = 800,
    bool reduced = false,
    Widget? content,
    GlobalKey<AppRefreshState>? refreshKey}) async {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    home: MediaQuery(
      data: MediaQueryData(size: Size(390, height), disableAnimations: reduced),
      child: Scaffold(
        body: AppRefresh(
          key: refreshKey,
          onRefresh: refresh,
          child: ListView(
            physics: AppRefresh.physics,
            children: [content ?? const SizedBox(height: 80)],
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<TestGesture> _start(WidgetTester tester) async {
  final drag = await tester.startGesture(const Offset(195, 140));
  await drag.moveBy(const Offset(0, 20));
  await tester.pump();
  return drag;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}
