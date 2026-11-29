import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/privacy/privacy_guard.dart';

void main() {
  final security = SecurityService();
  setUp(security.unlock);
  tearDown(security.lock);

  testWidgets('重新锁定遮住编辑内容和读屏，恢复后保留原草稿', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = TextEditingController(text: '张三 768 元草稿');
    var lockedCallbacks = 0;
    FlutterSecureStorage.setMockInitialValues({'sec_mode': 'none'});
    try {
      await tester.pumpWidget(MaterialApp(
        home: PrivacyGuard(
          onLocked: () => lockedCallbacks++,
          child: Scaffold(body: TextField(controller: controller)),
        ),
      ));
      await tester.enterText(find.byType(TextField), '张三 888 元未保存');
      security.lock();
      await tester.pump();
      expect(find.byType(EditableText), findsNothing);
      expect(find.text('张三 888 元未保存'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('张三')), findsNothing);
      expect(lockedCallbacks, 1);
      expect(controller.text, '张三 888 元未保存');
      expect(find.text('验证后继续'), findsOneWidget);

      await tester.tap(find.text('验证后继续'));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsOneWidget);
      expect(find.text('张三 888 元未保存'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      semantics.dispose();
      controller.dispose();
    }
  });
}
