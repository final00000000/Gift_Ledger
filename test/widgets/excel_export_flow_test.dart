import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/excel_export.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:gift_ledger/widgets/excel_export_dialog.dart';

const _secureStorageChannel =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    messenger.setMockMethodCallHandler(
        _secureStorageChannel, (_) async => null);
    await SecurityService().init();
    SecurityService().unlock();
  });

  tearDown(() {
    SecurityService().lock();
    messenger.setMockMethodCallHandler(_secureStorageChannel, null);
  });

  testWidgets('年份和礼簿筛选条件会返回给导出流程', (tester) async {
    ExcelExportFilter? result;
    await _mount(tester, onOpen: (context) async {
      result = await ExcelExportDialog.show(context, options: _options());
    });

    await tester.tap(find.text('打开筛选器'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('excel-export-year')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025 年'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('excel-export-book')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('测试礼簿'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('excel-export-confirm')));
    await tester.pumpAndSettle();

    expect(result?.year, 2025);
    expect(result?.eventBookId, 1);
  });

  testWidgets('筛选器打开期间重新上锁会关闭界面', (tester) async {
    await _mount(tester, onOpen: (context) {
      ExcelExportDialog.show(context, options: _options());
    });

    await tester.tap(find.text('打开筛选器'));
    await tester.pumpAndSettle();
    expect(find.text('导出 Excel 表格'), findsOneWidget);

    SecurityService().lock();
    await tester.pumpAndSettle();

    expect(find.text('导出 Excel 表格'), findsNothing);
  });
}

Future<void> _mount(
  WidgetTester tester, {
  required void Function(BuildContext context) onOpen,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => onOpen(context),
            child: const Text('打开筛选器'),
          ),
        ),
      ),
    ),
  ));
}

ExcelExportOptions _options() => ExcelExportOptions(
      years: const [2025, 2026],
      books: [
        EventBook(
          id: 1,
          name: '测试礼簿',
          type: '婚礼',
          date: DateTime(2026),
        ),
      ],
    );
