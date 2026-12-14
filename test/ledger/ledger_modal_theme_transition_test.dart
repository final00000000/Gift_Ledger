import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/contacts/contact_editor.dart';

import 'contact_test_service.dart';

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('联系人弹层保持打开时背景和输入同步跟随系统主题', (tester) async {
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    final service = ContactTestService(contacts: []);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showContactEditor(context, service: service),
            child: const Text('打开联系人'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('打开联系人'));
    await tester.pumpAndSettle();
    final name = find.byWidgetPredicate((widget) =>
        widget is TextField && widget.decoration?.labelText == '姓名');
    await tester.enterText(name, '主题切换保留草稿');
    FocusManager.instance.primaryFocus?.unfocus();

    for (final brightness in [Brightness.dark, Brightness.light]) {
      dispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      final colors =
          brightness == Brightness.dark ? AppColors.dark : AppColors.light;
      final surface = tester
          .widgetList<Material>(find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Material),
          ))
          .first;
      expect(surface.color, colors.surface);
      expect(tester.widget<TextField>(name).controller!.text, '主题切换保留草稿');
      expect(Theme.of(tester.element(name)).brightness, brightness);
      expect(tester.takeException(), isNull);
    }
    expect(service.savedContact, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 55)));
}
