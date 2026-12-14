import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/security_service.dart';

import 'privacy_record_list_test.dart' show CountingRecordStorage;

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);

  testWidgets('搜索条件在锁定时移出输入和读屏，解锁保留原词且不重查数据', (tester) async {
    const query = '隐私测试联系人';
    final semantics = tester.ensureSemantics();
    try {
      final storage = CountingRecordStorage();

      await tester.pumpWidget(
        MaterialApp(home: RecordListScreen(storageService: storage)),
      );
      await tester.pumpAndSettle();
      final controller =
          tester.widget<TextField>(find.byType(TextField)).controller!;
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(controller.text, query);
      final readsBeforeLock = (storage.giftReads, storage.guestReads);

      security.lock();
      await tester.pump();
      expect(find.byType(EditableText, skipOffstage: false), findsNothing);
      expect(find.textContaining(query, skipOffstage: false), findsNothing);
      expect(find.bySemanticsLabel(RegExp(query)), findsNothing);
      expect(find.text('搜索条件已隐藏'), findsOneWidget);
      expect(find.text('恢复显示'), findsOneWidget);
      expect(controller.text, query);

      security.unlock();
      await tester.pump();
      final restored =
          tester.widget<TextField>(find.byType(TextField)).controller!;
      expect(identical(restored, controller), isTrue);
      expect(restored.text, query);
      expect(storage.giftReads, readsBeforeLock.$1);
      expect(storage.guestReads, readsBeforeLock.$2);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(storage.listeners, isEmpty);
    } finally {
      semantics.dispose();
    }
  });
}
