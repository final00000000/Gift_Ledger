import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/update_target.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/services/update/update_controller.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/contacts/contact_editor.dart';
import 'package:gift_ledger/widgets/custom_numpad.dart';
import 'package:gift_ledger/widgets/export_dialogs.dart';
import 'package:gift_ledger/widgets/lunar_calendar_picker.dart';
import 'package:gift_ledger/widgets/pin_code_dialog.dart';
import 'package:gift_ledger/widgets/update/update_prompt_dialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ledger/contact_test_service.dart';
import '../update/update_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    await ConfigService().init();
  });
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  final cases = <String, void Function(BuildContext)>{
    'lunar-calendar': (context) => showDialog<DateTime>(
          context: context,
          builder: (_) => LunarCalendarPicker(
            initialDate: DateTime(2026, 11, 29),
            firstDate: DateTime(2020),
            lastDate: DateTime(2030),
          ),
        ),
    'pin-code': (context) => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const PinCodeDialog(isSettingPin: true),
        ),
    'numpad': (context) => showModalBottomSheet<void>(
          context: context,
          builder: (_) => CustomNumpad(onDigitPressed: (_) {}, onDelete: () {}),
        ),
    'contact-editor': (context) =>
        showContactEditor(context, service: ContactTestService(contacts: [])),
    'export': ExportDialogs.showExportOptions,
    'import': (context) => ExportDialogs.showImportOptions(context, () {}),
    'update': (context) => showDialog<UpdatePromptDialogResult>(
          context: context,
          builder: (_) => const UpdatePromptDialog(
              target: UpdateTarget(
            channel: UpdateChannel.stable,
            platform: UpdatePlatform.android,
            version: '1.4.1',
            buildNumber: 1040199,
            notes: '修复问题，优化夜间阅读体验',
          )),
        ),
  };
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final entry in cases.entries) {
      testWidgets('${entry.key} 弹层使用 ${mode.name} 外观', (tester) async {
        tester.view.physicalSize = const Size(390, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final update = FakeUpdateController.available();
        addTearDown(update.dispose);
        await tester.pumpWidget(ChangeNotifierProvider<UpdateController>.value(
          value: update,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
                body: Builder(
                    builder: (context) => TextButton(
                          onPressed: () => entry.value(context),
                          child: const Text('打开'),
                        ))),
          ),
        ));
        await tester.tap(find.text('打开'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final expected =
            mode == ThemeMode.dark ? AppColors.dark : AppColors.light;
        final themedSurface = find.byWidgetPredicate((widget) {
          if (widget is Container && widget.decoration is BoxDecoration) {
            final color = (widget.decoration! as BoxDecoration).color;
            return color == expected.surface || color == expected.background;
          }
          if (widget is Material) {
            return widget.color == expected.surface ||
                widget.color == expected.background;
          }
          return false;
        });
        expect(themedSurface, findsWidgets,
            reason: '${entry.key} 必须存在与当前主题一致的弹层背景');
        await tester.pumpWidget(const SizedBox.shrink());
      }, timeout: const Timeout(Duration(seconds: 30)));
    }
  }
}
