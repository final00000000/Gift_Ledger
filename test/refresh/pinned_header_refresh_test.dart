import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/app_refresh.dart';
import 'package:gift_ledger/widgets/refresh/flow_refresh_indicator.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../record_list_screen_test.dart' show FakeRecordListStorageService;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final direction in <bool?>[null, true, false]) {
    final title = direction == null ? '全部记录' : (direction ? '收礼记录' : '送礼记录');
    for (final offset in [32.0, 160.0]) {
      testWidgets('$title 从偏移 $offset 连续下拉可展开标题并衔接刷新', (tester) async {
        final mounted = await _mount(tester, direction);
        final storage = mounted.storage;
        final position = _position(tester)..jumpTo(offset);
        await tester.pump();
        final drag = await _start(tester);

        // 返回顶部的距离只用于滚动和展开标题。
        await drag.moveBy(Offset(0, position.pixels));
        await tester.pump();
        expect(position.pixels, 0);
        expect(find.byType(FlowRefreshIndicator), findsNothing);
        expect(storage.reads, 1);

        mounted.overscrolls.clear();
        await drag.moveBy(const Offset(0, 60));
        await tester.pump();
        expect(
            _visual(tester).progress, closeTo(_pullProgress(mounted), 0.001));
        expect(_visual(tester).phase, FlowRefreshPhase.pulling);
        await drag.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(
            _visual(tester).progress, closeTo(_pullProgress(mounted), 0.001));
        expect(_visual(tester).phase, FlowRefreshPhase.armed);
        expect(storage.reads, 1);

        await tester.pump(const Duration(milliseconds: 100));
        await drag.up();
        await tester.pumpAndSettle();
        expect(storage.reads, 2);
        expect(position.pixels, 0);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('单次移动跨过顶部时只计算实际越界距离', (tester) async {
    final mounted = await _mount(tester, null);
    final storage = mounted.storage;
    final position = _position(tester)..jumpTo(160);
    await tester.pump();
    final drag = await _start(tester);

    await drag.moveBy(Offset(0, position.pixels + 40));
    await tester.pump();
    expect(position.pixels, 0);
    expect(_visual(tester).progress, closeTo(_pullProgress(mounted), 0.001));
    expect(_visual(tester).progress, greaterThan(0));
    expect(_visual(tester).progress, lessThan(1));
    expect(_visual(tester).phase, FlowRefreshPhase.pulling);

    await tester.pump(const Duration(milliseconds: 100));
    await drag.up();
    await tester.pumpAndSettle();
    expect(storage.reads, 1);
  });
}

class _CountingStorage extends FakeRecordListStorageService {
  _CountingStorage(bool? direction)
      : super(
          gifts: List.generate(
            60,
            (index) => Gift(
              id: index + 1,
              guestId: 1,
              amount: 100,
              isReceived: direction ?? true,
              eventType: EventTypes.wedding,
              date: DateTime(2026, 1, 1).add(Duration(minutes: index)),
            ),
          ),
          guests: [Guest(id: 1, name: '测试联系人', relationship: '朋友')],
        );

  int reads = 0;

  @override
  Future<List<Gift>> getAllGifts() async {
    reads++;
    return gifts;
  }
}

class _Mounted {
  _Mounted(this.storage, this.overscrolls);
  final _CountingStorage storage;
  final List<double> overscrolls;
}

double _pullProgress(_Mounted mounted) =>
    mounted.overscrolls
        .where((delta) => delta < 0)
        .fold<double>(0, (sum, delta) => sum - delta) /
    AppRefresh.triggerDistance;

Future<_Mounted> _mount(WidgetTester tester, bool? direction) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 950);
  addTearDown(tester.view.reset);
  final storage = _CountingStorage(direction);
  final overscrolls = <double>[];
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: NotificationListener<ScrollNotification>(
      onNotification: (event) {
        if (event is OverscrollNotification && event.dragDetails != null) {
          overscrolls.add(event.overscroll);
        }
        return false;
      },
      child: RecordListScreen(isReceived: direction, storageService: storage),
    ),
  ));
  await tester.pumpAndSettle();
  return _Mounted(storage, overscrolls);
}

ScrollPosition _position(WidgetTester tester) {
  final scrollables = find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  );
  final states = scrollables
      .evaluate()
      .map((element) => (element as StatefulElement).state as ScrollableState);
  return states
      .map((state) => state.position)
      .firstWhere((position) => position.axisDirection == AxisDirection.down);
}

Future<TestGesture> _start(WidgetTester tester) async {
  final drag = await tester.startGesture(const Offset(195, 350));
  await drag.moveBy(const Offset(0, 20));
  await tester.pump();
  return drag;
}

FlowRefreshIndicator _visual(WidgetTester tester) =>
    tester.widget(find.byType(FlowRefreshIndicator));
