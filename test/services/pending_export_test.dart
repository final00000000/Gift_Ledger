import 'dart:io';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/export_service.dart';

class _SavePicker extends FilePicker {
  String? path;
  String? name;
  @override
  Future<String?> saveFile(
      {String? dialogTitle,
      String? fileName,
      String? initialDirectory,
      FileType type = FileType.any,
      List<String>? allowedExtensions,
      Uint8List? bytes,
      bool lockParentWindow = false}) async {
    name = fileName;
    return path;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => debugDefaultTargetPlatformOverride = null);
  final gift = Gift(
      guestId: 1,
      amount: 800,
      isReceived: false,
      eventType: '乔迁',
      date: DateTime(2026, 11, 1));
  Future<String?> export() => ExportService().exportPendingListToExcel(
      gifts: [gift],
      guestMap: {1: Guest(id: 1, name: '测试联系人', relationship: '朋友')},
      listType: '待收');

  for (final platform in [
    TargetPlatform.windows,
    TargetPlatform.macOS,
    TargetPlatform.linux
  ]) {
    test('$platform 清单直接另存为，保存真实表格并支持取消', () async {
      debugDefaultTargetPlatformOverride = platform;
      final picker = _SavePicker();
      FilePicker.platform = picker;
      final folder = await Directory.systemTemp.createTemp('gift-export-test-');
      try {
        expect(ExportService().pendingListUsesShareSheet, isFalse);
        picker.path = '${folder.path}/pending.xlsx';
        expect(await export(), picker.path);
        final excel = Excel.decodeBytes(await File(picker.path!).readAsBytes());
        expect(excel.tables.values.first.rows[1][0]!.value.toString(), '测试联系人');
        expect(num.parse(excel.tables.values.first.rows[1][3]!.value.toString()),
            800);
        expect(picker.name, contains('待收清单'));
        picker.path = null;
        expect(await export(), isNull);
      } finally {
        await folder.delete(recursive: true);
      }
    });
  }
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('$platform 保留移动端分享入口', () {
      debugDefaultTargetPlatformOverride = platform;
      expect(ExportService().pendingListUsesShareSheet, isTrue);
    });
  }
}
