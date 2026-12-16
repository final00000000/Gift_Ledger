import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/add_record_screen.dart';
import 'package:gift_ledger/screens/batch_add_screen.dart';
import 'package:gift_ledger/screens/event_book_list_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/storage_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/lunar_calendar_picker.dart';
import 'package:gift_ledger/widgets/pin_code_dialog.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    await ConfigService().init();
    await SecurityService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('新增记录页面关闭后完成日期选择不会更新已销毁页面', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await _pumpPageInNestedNavigator(
      tester,
      navigatorKey,
      AddRecordScreen(storageService: _AddRecordStorage()),
    );

    await tester.ensureVisible(find.text('日期').first);
    await tester.tap(find.text('日期').first);
    await tester.pumpAndSettle();
    expect(find.byType(LunarCalendarPicker), findsOneWidget);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await _confirmDatePicker(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('批量录入页面关闭后完成日期选择不会更新已销毁页面', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await _pumpPageInNestedNavigator(
      tester,
      navigatorKey,
      BatchAddScreen(
        eventBook: EventBook(
            id: 1, name: '婚礼', type: '婚礼', date: DateTime(2026, 1, 1)),
        ledgerService: const LedgerService(),
      ),
    );

    await tester.ensureVisible(find.text('默认日期').first);
    await tester.tap(find.text('默认日期').first);
    await tester.pumpAndSettle();
    expect(find.byType(LunarCalendarPicker), findsOneWidget);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await _confirmDatePicker(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('活动簿表单关闭后完成日期选择不会更新已销毁表单', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await _pumpPageInNestedNavigator(
      tester,
      navigatorKey,
      EventBookListScreen(storageService: _EventBookListStorage()),
    );

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('活动日期'));
    await tester.pumpAndSettle();
    expect(find.byType(LunarCalendarPicker), findsOneWidget);

    // 日期弹窗使用根 Navigator，先关闭承载表单的底部弹层。
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    await _confirmDatePicker(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('PIN 弹窗在六位输入延迟期间关闭后不会更新已销毁弹窗', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: AppTheme.lightTheme,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const PinCodeDialog(isSettingPin: true),
            ),
            child: const Text('打开 PIN 弹窗'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开 PIN 弹窗'));
    await tester.pumpAndSettle();

    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    navigatorKey.currentState!.pop();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpPageInNestedNavigator(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigatorKey,
  Widget page,
) async {
  tester.view.physicalSize = const Size(1000, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Navigator(
      key: navigatorKey,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SizedBox.shrink()),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  unawaited(navigatorKey.currentState!.push<void>(
    MaterialPageRoute<void>(builder: (_) => page),
  ));
  await tester.pumpAndSettle();
}

Future<void> _confirmDatePicker(WidgetTester tester) async {
  expect(find.byType(LunarCalendarPicker), findsOneWidget);
  await tester.tap(find.text('确定').last);
  await tester.pumpAndSettle();
}

class _AddRecordStorage implements AddRecordStorage {
  @override
  Future<List<Guest>> getAllGuests() async => const [];

  @override
  Future<List<Gift>> getPendingReceipts() async => const [];

  @override
  Future<List<Gift>> getUnreturnedGifts() async => const [];

  @override
  Future<void> saveGiftWithGuest(Gift gift, Guest guest) async {}

  @override
  Future<int> updateGift(Gift gift) async => 1;

  @override
  Future<int> updateGuest(Guest guest) async => 1;

  @override
  Future<int> updateReturnStatus(int giftId,
          {required bool isReturned, int? relatedRecordId}) async =>
      1;
}

class _EventBookListStorage extends ChangeNotifier implements StorageService {
  @override
  Future<List<EventBook>> getAllEventBooks() async => const [];

  @override
  Future<Map<int, int>> getEventBookGiftCounts(List<int> ids) async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
