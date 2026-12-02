import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import 'storage_service.dart';
import 'backup/backup_service.dart';
import 'export_download_stub.dart'
    if (dart.library.js_interop) 'export_download_web.dart';

class ImportResult {
  final int insertedGuests;
  final int insertedGifts;
  final List<String> errors;

  ImportResult({
    required this.insertedGuests,
    required this.insertedGifts,
    this.errors = const [],
  });
}

class _ExportPayload {
  final List<Map<String, dynamic>> guests;
  final List<Map<String, dynamic>> gifts;
  final List<Map<String, dynamic>> eventBooks;

  const _ExportPayload({
    required this.guests,
    required this.gifts,
    required this.eventBooks,
  });
}

class ExportService {
  /// 移动端通过系统分享保存；桌面另存为，浏览器下载。
  bool get pendingListUsesShareSheet => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final StorageService _storage = StorageService();
  final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  static const MethodChannel _androidFileSaverChannel =
      MethodChannel('com.giftmoney.gift_ledger/file_saver');

  Future<String?> exportToJson() async {
    final bytes = await BackupService().exportBytes();
    return _saveFile(
        bytes: bytes,
        fileName: '随礼记_完整备份_${_dateFormat.format(DateTime.now())}.json');
  }

  Future<String?> exportRecoverySnapshot() async {
    final bytes = await BackupService().lastRecoveryBytes();
    if (bytes == null) throw StateError('尚未生成恢复前快照');
    return _saveFile(bytes: bytes, fileName: '随礼记_恢复前快照.json');
  }

  Future<String?> exportToExcel() async {
    try {
      final guests = await _storage.getAllGuests();
      final gifts = await _storage.getAllGifts();
      final eventBooks = await _storage.getAllEventBooks();
      final fileBytes = await compute(
        _exportToExcelInBackground,
        _ExportPayload(
          guests: guests.map((guest) => guest.toMap()).toList(),
          gifts: gifts.map((gift) => gift.toMap()).toList(),
          eventBooks: eventBooks.map((eventBook) => eventBook.toMap()).toList(),
        ),
      );

      if (fileBytes != null) {
        final fileName = '随礼记_数据_${_dateFormat.format(DateTime.now())}.xlsx';
        return await _saveFile(
          bytes: fileBytes,
          fileName: fileName,
        );
      }
      return null;
    } catch (e) {
      throw Exception('导出 Excel 失败: $e');
    }
  }

  static List<int>? _exportToExcelInBackground(_ExportPayload payload) {
    final guests = payload.guests.map(Guest.fromMap).toList();
    final gifts = payload.gifts.map(Gift.fromMap).toList();
    final guestMap = {for (final guest in guests) guest.id!: guest};
    final dateFormat = DateFormat('yyyy-MM-dd');

    final excel = Excel.createExcel();
    final sheet = excel['Sheet1'];

    const headers = ['姓名', '关系', '类型', '事由', '金额', '日期', '备注'];
    sheet.appendRow(headers.map((header) => TextCellValue(header)).toList());

    for (final gift in gifts) {
      final guest = guestMap[gift.guestId];
      final guestName = guest?.name ?? '未知';
      final relationship = guest?.relationship ?? '其他';

      sheet.appendRow([
        TextCellValue(guestName),
        TextCellValue(relationship),
        TextCellValue(gift.isReceived ? '收礼' : '送礼'),
        TextCellValue(gift.eventType),
        DoubleCellValue(gift.amount),
        TextCellValue(dateFormat.format(gift.date)),
        TextCellValue(gift.note ?? ''),
      ]);
    }

    return excel.encode();
  }

  /// 导出待处理清单到Excel
  Future<String?> exportPendingListToExcel({
    required List<Gift> gifts,
    required Map<int, Guest> guestMap,
    required String listType, // '未还' 或 '待收'
  }) async {
    try {
      var excel = Excel.createExcel();
      Sheet sheet = excel['Sheet1'];

      List<String> headers = ['姓名', '关系', '事由', '金额', '日期', '已过天数', '提醒次数'];
      sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());

      for (var gift in gifts) {
        final guest = guestMap[gift.guestId];
        final guestName = guest?.name ?? '未知';
        final relationship = guest?.relationship ?? '其他';
        final daysPassed = DateTime.now().difference(gift.date).inDays;

        List<CellValue> row = [
          TextCellValue(guestName),
          TextCellValue(relationship),
          TextCellValue(gift.eventType),
          DoubleCellValue(gift.amount),
          TextCellValue(_dateFormat.format(gift.date)),
          IntCellValue(daysPassed),
          IntCellValue(gift.remindedCount),
        ];
        sheet.appendRow(row);
      }

      final fileName =
          '随礼记_$listType清单_${_dateFormat.format(DateTime.now())}.xlsx';
      final fileBytes = excel.encode();

      if (fileBytes != null) {
        if (!pendingListUsesShareSheet) {
          return _saveFile(bytes: fileBytes, fileName: fileName);
        }
        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/$fileName');
        await tempFile.writeAsBytes(fileBytes, flush: true);
        return tempFile.path;
      }
      return null;
    } catch (e) {
      throw Exception('导出待处理清单失败: $e');
    }
  }

  Future<ShareResult> shareFile(String path, {required Rect sharePositionOrigin}) async {
    final file = File(path);
    if (!await file.exists()) {
      throw Exception('分享失败：文件不存在');
    }

    final mimeType = path.endsWith('.json')
        ? 'application/json'
        : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

    return Share.shareXFiles(
      [XFile(path, mimeType: mimeType)],
      text: '随礼记数据导出',
      sharePositionOrigin: sharePositionOrigin,
    );
  }

  Future<String?> _saveFile({
    required List<int> bytes,
    required String fileName,
  }) async {
    if (kIsWeb) {
      return downloadExport(Uint8List.fromList(bytes), fileName);
    }
    if (Platform.isAndroid) {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$fileName');
      await tempFile.writeAsBytes(bytes, flush: true);

      final mimeType = fileName.endsWith('.json')
          ? 'application/json'
          : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

      try {
        final saved = await _androidFileSaverChannel.invokeMethod<bool>(
          'saveAs',
          {
            'sourcePath': tempFile.path,
            'fileName': fileName,
            'mimeType': mimeType,
          },
        );

        if (saved == true) {
          return '已保存：$fileName';
        }
        return null; // User cancelled
      } on PlatformException catch (e) {
        debugPrint('Export save error: $e');
        throw Exception('保存文件失败: ${e.message ?? e.code}');
      } finally {
        try {
          await tempFile.delete();
        } catch (_) {
          // ignore
        }
      }
    }

    // Desktop & iOS: FilePicker works reliably for "Save As"
    try {
      // iOS 端 saveFile 需要传入 bytes，由插件完成写入与导出（不应再自行写文件）。
      if (Platform.isIOS) {
        final savedPath = await FilePicker.platform.saveFile(
          dialogTitle: '保存导出文件',
          fileName: fileName,
          type: FileType.custom,
          allowedExtensions: [fileName.split('.').last],
          bytes: Uint8List.fromList(bytes),
        );

        if (savedPath == null) return null; // User cancelled
        return '已保存：$fileName';
      }

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: '保存导出文件',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [fileName.split('.').last],
      );

      if (outputFile == null) return null; // User cancelled

      final file = File(outputFile);
      await file.writeAsBytes(bytes, flush: true);
      return outputFile;
    } catch (e) {
      debugPrint('Export save error: $e');
      throw Exception('保存文件失败: $e');
    }
  }

  // --- Import Methods ---

  /// 仅供明确确认后的程序调用；交互入口使用恢复页预检。
  Future<ImportResult> importFromJson(String filePath) async {
    final service = BackupService();
    final plan = await service.preview(await service.readPath(filePath));
    await service.apply(plan);
    return ImportResult(
        insertedGuests: plan.newGuests, insertedGifts: plan.newGifts);
  }

  Future<ImportResult> importFromExcel(String filePath) async {
    int newGuests = 0;
    int newGifts = 0;
    List<String> errors = [];

    try {
      final contacts = await _storage.getAllGuests();
      var bytes = await File(filePath).readAsBytes();
      var excel = Excel.decodeBytes(bytes);

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table];
        if (sheet == null) continue;

        // 严格校验表头
        if (sheet.rows.isEmpty) {
          throw Exception('表格为空');
        }

        var headerRow = sheet.rows.first;
        Map<String, int> columnIndex = {};

        for (int i = 0; i < headerRow.length; i++) {
          final cellValue = _getCellValue(headerRow.elementAtOrNull(i)).trim();
          if (cellValue.isNotEmpty) {
            columnIndex[cellValue] = i;
          }
        }

        // 检查必需列
        final requiredColumns = {'姓名', '金额', '类型'};
        final missingColumns = requiredColumns
            .where((col) => !columnIndex.containsKey(col))
            .toList();

        if (missingColumns.isNotEmpty) {
          throw Exception(
              'Excel缺少必需列: ${missingColumns.join(", ")}\n必需列为: 姓名、金额、类型');
        }

        final nameIdx = columnIndex['姓名']!;
        final amountIdx = columnIndex['金额']!;
        final typeIdx = columnIndex['类型']!;
        final relationIdx = columnIndex['关系'];
        final eventIdx = columnIndex['事由'];
        final dateIdx = columnIndex['日期'];
        final noteIdx = columnIndex['备注'];

        // 获取现有所有礼金记录用于重复检测
        final existingGifts = await _storage.getAllGifts();
        final seenGiftKeys = existingGifts
            .map((gift) => [
                  gift.guestId,
                  gift.amount,
                  gift.isReceived,
                  gift.date.year,
                  gift.date.month,
                  gift.date.day,
                ].join('|'))
            .toSet();

        // 处理数据行（跳过表头）
        for (int rowIndex = 1; rowIndex < sheet.rows.length; rowIndex++) {
          var row = sheet.rows[rowIndex];
          if (row.isEmpty) continue;

          try {
            // 解析必需字段
            final nameVal = _getCellValue(row.elementAtOrNull(nameIdx)).trim();
            if (nameVal.isEmpty) {
              errors.add('第${rowIndex + 1}行: 姓名不能为空');
              continue;
            }

            final amountVal = _getDoubleValue(row.elementAtOrNull(amountIdx));
            if (amountVal <= 0) {
              errors.add('第${rowIndex + 1}行: 金额必须大于0');
              continue;
            }

            final typeVal = _getCellValue(row.elementAtOrNull(typeIdx)).trim();
            if (typeVal.isEmpty) {
              errors.add('第${rowIndex + 1}行: 类型不能为空');
              continue;
            }

            // 解析类型
            bool isReceived;
            if (typeVal.contains('收')) {
              isReceived = true;
            } else if (typeVal.contains('送')) {
              isReceived = false;
            } else {
              errors.add('第${rowIndex + 1}行: 类型必须为"收礼"或"送礼"，当前值: $typeVal');
              continue;
            }

            // 解析可选字段
            final relationVal = relationIdx != null
                ? _getCellValue(row.elementAtOrNull(relationIdx),
                    defaultVal: '其他')
                : '其他';
            final eventVal = eventIdx != null
                ? _getCellValue(row.elementAtOrNull(eventIdx), defaultVal: '其他')
                : '其他';
            final dateVal = dateIdx != null
                ? _getDateValue(row.elementAtOrNull(dateIdx))
                : DateTime.now();
            final noteVal = noteIdx != null
                ? _getCellValue(row.elementAtOrNull(noteIdx))
                : '';

            // 处理 Guest
            int guestId;
            final matches =
                contacts.where((guest) => guest.name == nameVal).toList();
            if (matches.length > 1) {
              errors.add('第${rowIndex + 1}行: 同名联系人不唯一，请先在联系人页核对');
              continue;
            }
            final existingGuest = matches.isEmpty ? null : matches.single;
            if (existingGuest != null) {
              guestId = existingGuest.id!;
            } else {
              final newGuest = Guest(name: nameVal, relationship: relationVal);
              guestId = await _storage.insertGuest(newGuest);
              contacts.add(newGuest.copyWith(id: guestId));
              newGuests++;
            }

            final giftKey = [
              guestId,
              amountVal,
              isReceived,
              dateVal.year,
              dateVal.month,
              dateVal.day,
            ].join('|');
            final isDuplicate = seenGiftKeys.contains(giftKey);

            if (isDuplicate) {
              errors.add(
                  '第${rowIndex + 1}行: 检测到重复数据，已跳过 ($nameVal, ¥$amountVal, ${_dateFormat.format(dateVal)})');
              continue;
            }

            // 插入 Gift
            final gift = Gift(
              guestId: guestId,
              amount: amountVal,
              isReceived: isReceived,
              eventType: eventVal,
              date: dateVal,
              note: noteVal.isNotEmpty ? noteVal : null,
            );

            await _storage.insertGift(gift);
            seenGiftKeys.add(giftKey);
            newGifts++;
          } catch (e) {
            errors.add('第${rowIndex + 1}行解析失败: $e');
            continue;
          }
        }
      }
    } catch (e) {
      throw Exception('Excel读取失败: $e');
    }

    return ImportResult(
        insertedGuests: newGuests, insertedGifts: newGifts, errors: errors);
  }

  // --- Helpers ---

  String _getCellValue(Data? data, {String defaultVal = ''}) {
    if (data == null || data.value == null) return defaultVal;
    final cell = data.value;
    return cell.toString();
  }

  double _getDoubleValue(Data? data) {
    if (data == null || data.value == null) return 0.0;
    final cell = data.value;
    if (cell is DoubleCellValue) return cell.value;
    if (cell is IntCellValue) return cell.value.toDouble();
    if (cell is TextCellValue)
      return double.tryParse(cell.value.toString()) ?? 0.0;
    return 0.0;
  }

  DateTime _getDateValue(Data? data) {
    if (data == null || data.value == null) return DateTime.now();
    final cell = data.value;

    if (cell is DateCellValue) {
      return DateTime(cell.year, cell.month, cell.day, 0, 0);
    }
    if (cell is TextCellValue) {
      try {
        return DateTime.parse(cell.value.toString());
      } catch (_) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }
}

extension ListGetOrNull<T> on List<T> {
  T? elementAtOrNull(int index) {
    if (index >= 0 && index < length) return this[index];
    return null;
  }
}
