import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_critical_flows_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    await ConfigService().init();
    // 单例初始化 Future 必须在各 testWidgets 的独立 FakeAsync 区域之外完成。
    await SecurityService().init();
    await initializeDateFormatting('zh_CN');
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  for (final received in [true, false]) {
    testWidgets('已打开${received ? '收礼' : '送礼'}详情随系统切暗重新解析强调色', (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final guest = Guest(id: 1, name: '测试联系人', relationship: '朋友');
      final gift = Gift(
        id: 1,
        guestId: 1,
        amount: 600,
        isReceived: received,
        eventType: '婚礼',
        date: DateTime(2026, 11, 29),
      );
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RecordListScreen(
            storageService: FakeRecordListStorageService(
          gifts: [gift],
          guests: [guest],
        )),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('测试联系人'));
        // 解锁服务复用已完成的初始化 Future，在真实异步区域等待续体。
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget,
          reason: '点击记录后必须先完成异步解锁并打开详情');
      final icon = find.descendant(
        of: find.byType(BottomSheet),
        matching:
            find.byIcon(received ? Icons.arrow_downward : Icons.arrow_upward),
      );
      expect(icon, findsOneWidget);
      final light = received ? AppColors.light.primary : AppColors.light.accent;
      final dark = received ? AppColors.dark.primary : AppColors.dark.accent;
      expect(tester.widget<Icon>(icon).color, light);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(tester.widget<Icon>(icon).color, dark);
      expect(find.text('编辑'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
