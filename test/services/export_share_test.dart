import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/export_service.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  test('分享清单把有效弹出位置传给 iOS，取消状态原样返回', () async {
    final directory =
        await Directory.systemTemp.createTemp('gift-ledger-share-');
    final file =
        await File('${directory.path}/pending.xlsx').writeAsBytes([1, 2, 3]);
    MethodCall? call;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (value) async {
      call = value;
      return '';
    });
    try {
      final result = await ExportService().shareFile(file.path,
          sharePositionOrigin: const Rect.fromLTWH(280, 40, 48, 48));
      expect(call?.method, 'shareFilesWithResult');
      expect(call?.arguments['originWidth'], 48);
      expect(call?.arguments['originX'], 280);
      expect(call?.arguments['paths'], [file.path]);
      expect(result.status, ShareResultStatus.dismissed);
    } finally {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      await file.delete();
      await directory.delete();
    }
  });
}
