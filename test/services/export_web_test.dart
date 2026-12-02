@TestOn('browser')
library;

import 'dart:js_interop';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/export_service.dart';
import 'package:web/web.dart' as web;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('浏览器清单导出生成可下载 Excel，不调用本地文件或 saveFile', () async {
    String? name;
    String? blobUrl;
    final handler = ((web.Event event) {
      final target = event.target;
      if (target != null && (target as web.Element).tagName == 'A') {
        final anchor = target as web.HTMLAnchorElement;
        name = anchor.download;
        blobUrl = anchor.href;
        event.preventDefault();
      }
    }).toJS;
    web.document.addEventListener('click', handler);
    try {
      expect(ExportService().pendingListUsesShareSheet, isFalse);
      final result = await ExportService().exportPendingListToExcel(gifts: [
        Gift(
            guestId: 1,
            amount: 500,
            isReceived: true,
            eventType: '婚礼',
            date: DateTime(2026, 11, 1))
      ], guestMap: {
        1: Guest(id: 1, name: '浏览器测试', relationship: '朋友')
      }, listType: '未还');
      expect(result, startsWith('已开始下载'));
      expect(name, endsWith('.xlsx'));
      expect(blobUrl, startsWith('blob:'));
      final response = await web.window.fetch(blobUrl!.toJS).toDart;
      final bytes = (await response.arrayBuffer().toDart).toDart.asUint8List();
      final excel = Excel.decodeBytes(bytes);
      expect(excel.tables.values.first.rows[1][0]!.value.toString(), '浏览器测试');
    } finally {
      web.document.removeEventListener('click', handler);
      if (blobUrl != null) web.URL.revokeObjectURL(blobUrl!);
    }
  });
}
