import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/attachments/attachment_store.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/widgets/attachments/receipt_image.dart';

class MissingReceiptStore extends AttachmentStore {
  int reads = 0;
  @override
  Future<Uint8List> loadThumbnail(String id) async {
    reads++;
    throw const FormatException('missing');
  }
}

void main() {
  final security = SecurityService();
  setUp(security.lock);
  tearDown(security.lock);

  testWidgets('锁态不读取图片，重锁移除图片内容与错误文本', (tester) async {
    final store = MissingReceiptStore();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox.square(
                dimension: 200,
                child: ReceiptImage(id: 'receipt', store: store)))));
    expect(store.reads, 0);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    security.unlock();
    await tester.pumpAndSettle();
    expect(store.reads, 1);
    expect(find.text('凭证无法读取\n请从备份恢复'), findsOneWidget);

    security.lock();
    await tester.pump();
    expect(find.byType(Image), findsNothing);
    expect(find.text('凭证无法读取\n请从备份恢复'), findsNothing);
    expect(store.reads, 1);
  });
}
