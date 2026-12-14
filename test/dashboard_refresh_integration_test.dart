import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gift_ledger/widgets/refresh/flow_refresh_indicator.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/dashboard_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/dashboard_computation_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/dashboard/dashboard_empty_state.dart';
import 'package:gift_ledger/widgets/hero_section.dart';
import 'package:gift_ledger/widgets/skeleton.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _timeout = Timeout(Duration(seconds: 55));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final hasRecords in [false, true]) {
    testWidgets('已有${hasRecords ? '记录' : '空态'}下拉刷新保留原内容，不闪骨架或重播入场',
        (tester) async {
      final completion = Completer<DashboardSnapshot>();
      var calls = 0;
      await _mount(tester, initial: _preview(hasRecords: hasRecords),
          loader: () {
        calls++;
        return completion.future;
      });
      final oldHero = tester.element(find.byType(HeroSection));
      expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
          hasRecords ? 300 : 0);
      await _refresh(tester);
      expect(calls, 1);
      expect(find.byType(FlowRefreshIndicator), findsOneWidget);
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      expect(find.byType(DashboardSkeleton), findsNothing);
      expect(tester.element(find.byType(HeroSection)), same(oldHero));
      _expectEntranceComplete(tester);
      if (!hasRecords) {
        expect(find.byType(DashboardEmptyState), findsOneWidget);
      }
      completion.complete(_preview(hasRecords: true, amount: 620).toSnapshot());
      await tester.pump();
      expect(find.text('已刷新'), findsNothing);
      expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
          620);
      expect(find.byType(DashboardSkeleton), findsNothing);
      _expectEntranceComplete(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, timeout: _timeout);
  }

  testWidgets('首页加载失败保留原快照，显示失败且可再次下拉恢复', (tester) async {
    var calls = 0;
    await _mount(tester, initial: _preview(hasRecords: true), loader: () async {
      calls++;
      if (calls == 1) throw StateError('数据库暂时不可读');
      return _preview(hasRecords: true, amount: 800).toSnapshot();
    });
    await _refresh(tester);
    expect(find.text('刷新失败，请重试'), findsOneWidget);
    expect(find.text('已刷新'), findsNothing);
    expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
        300);
    expect(find.byType(DashboardSkeleton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    await _refresh(tester);
    expect(calls, 2);
    expect(find.text('已刷新'), findsNothing);
    expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
        800);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('预览首页刷新继续使用内存数据，不读取未初始化数据库', (tester) async {
    await _mount(tester, initial: _preview(hasRecords: false));
    await _refresh(tester);
    expect(find.text('已刷新'), findsNothing);
    expect(find.byType(DashboardEmptyState), findsOneWidget);
    expect(find.byType(DashboardSkeleton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }, timeout: _timeout);

  for (final oldRequestFails in [false, true]) {
    testWidgets('后发读取先完成后，较旧${oldRequestFails ? '失败' : '成功'}结果不能覆盖新快照',
        (tester) async {
      final oldRead = Completer<DashboardSnapshot>();
      final newRead = Completer<DashboardSnapshot>();
      var calls = 0;
      await _mount(tester,
          initial: _preview(hasRecords: true),
          loader: () => calls++ == 0 ? oldRead.future : newRead.future);
      final state =
          tester.state<DashboardScreenState>(find.byType(DashboardScreen));
      state.refreshData();
      state.refreshData();
      expect(calls, 2, reason: '写入通知不得被未完成的旧请求吞掉');
      newRead.complete(_preview(hasRecords: true, amount: 900).toSnapshot());
      await tester.pumpAndSettle();
      expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
          900);
      if (oldRequestFails) {
        oldRead.completeError(StateError('过期读取失败'));
      } else {
        oldRead.complete(_preview(hasRecords: true, amount: 100).toSnapshot());
      }
      await tester.pumpAndSettle();
      expect(tester.widget<HeroSection>(find.byType(HeroSection)).totalReceived,
          900);
      expect(find.byType(DashboardSkeleton), findsNothing);
      expect(tester.takeException(), isNull);
    }, timeout: _timeout);
  }
}

DashboardPreviewData _preview({required bool hasRecords, double amount = 300}) {
  return DashboardPreviewData(
    totalReceived: hasRecords ? amount : 0,
    recentGifts: hasRecords
        ? [
            Gift(
              id: 1,
              guestId: 1,
              amount: amount,
              isReceived: true,
              eventType: '婚礼',
              date: DateTime(2026, 11, 29),
            ),
          ]
        : const [],
    guestMap: {1: Guest(id: 1, name: '刷新测试联系人', relationship: '朋友')},
  );
}

Future<void> _mount(WidgetTester tester,
    {required DashboardPreviewData initial,
    Future<DashboardSnapshot> Function()? loader}) async {
  tester.view.physicalSize = const Size(448, 950);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: DashboardScreen(previewData: initial, snapshotLoader: loader),
  ));
  await tester.pumpAndSettle();
}

Future<void> _refresh(WidgetTester tester) async {
  final gesture = await tester.startGesture(const Offset(224, 180));
  await gesture.moveBy(const Offset(0, 20));
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.moveBy(const Offset(0, 420));
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.up();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

void _expectEntranceComplete(WidgetTester tester) {
  final fades = tester.widgetList<FadeTransition>(find.ancestor(
      of: find.byType(HeroSection), matching: find.byType(FadeTransition)));
  expect(fades, isNotEmpty);
  expect(fades.every((fade) => fade.opacity.value == 1), isTrue,
      reason: '刷新已有内容时不得重播首页入场动画');
}
