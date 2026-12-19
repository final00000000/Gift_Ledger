import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/event_book.dart';
import '../models/excel_export.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/model_values.dart';
import 'ledger/ledger_snapshot.dart' show hasCentPrecision;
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

/// 导出服务读取的账本数据，以及导入时的原子写入边界。
abstract interface class ExportStorage {
  Future<List<Guest>> getAllGuests();
  Future<List<Gift>> getAllGifts();
  Future<List<EventBook>> getAllEventBooks();
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests);
}

class _StorageServiceExportAdapter implements ExportStorage {
  const _StorageServiceExportAdapter(this._storage);

  final StorageService _storage;

  @override
  Future<List<Guest>> getAllGuests() => _storage.getAllGuests();

  @override
  Future<List<Gift>> getAllGifts() => _storage.getAllGifts();

  @override
  Future<List<EventBook>> getAllEventBooks() => _storage.getAllEventBooks();

  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) =>
      _storage.insertGiftEntries(gifts, guests);
}

class _ExportPayload {
  final List<Map<String, dynamic>> guests;
  final List<Map<String, dynamic>> gifts;

  const _ExportPayload({
    required this.guests,
    required this.gifts,
  });
}

class ExportService {
  ExportService({ExportStorage? storage})
      : _storage = storage ?? _StorageServiceExportAdapter(StorageService());

  /// 移动端通过系统分享保存；桌面另存为，浏览器下载。
  bool get pendingListUsesShareSheet =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final ExportStorage _storage;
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

  Future<ExcelExportSnapshot> loadExcelExportSnapshot() async {
    final results = await Future.wait<Object>([
      _storage.getAllGifts(),
      _storage.getAllEventBooks(),
    ]);
    return ExcelExportSnapshot(
      gifts: results[0] as List<Gift>,
      books: results[1] as List<EventBook>,
    );
  }

  /// 只编码符合筛选条件的明细，供 UI 展示空结果且避免打开保存面板。
  Future<Uint8List> buildExcelBytes({
    ExcelExportSnapshot? snapshot,
    ExcelExportFilter filter = const ExcelExportFilter(),
  }) async {
    final exportSnapshot = snapshot ?? await loadExcelExportSnapshot();
    final selectedGifts =
        exportSnapshot.gifts.where(filter.matches).toList(growable: false);
    if (selectedGifts.isEmpty) throw const EmptyExcelExportException();
    final guests = await _storage.getAllGuests();

    final fileBytes = await compute(
      _exportToExcelInBackground,
      _ExportPayload(
        guests: guests.map((guest) => guest.toMap()).toList(growable: false),
        gifts:
            selectedGifts.map((gift) => gift.toMap()).toList(growable: false),
      ),
    );
    if (fileBytes == null) throw StateError('Excel 工作簿编码失败');
    return Uint8List.fromList(fileBytes);
  }

  Future<String?> exportToExcel({
    ExcelExportFilter filter = const ExcelExportFilter(),
  }) async {
    try {
      final fileBytes = await buildExcelBytes(filter: filter);
      return await saveExcelBytes(fileBytes);
    } on EmptyExcelExportException {
      rethrow;
    } catch (e) {
      throw Exception('导出 Excel 失败: $e');
    }
  }

  Future<String?> saveExcelBytes(Uint8List bytes) {
    final fileName = '随礼记_数据_${_dateFormat.format(DateTime.now())}.xlsx';
    return _saveFile(bytes: bytes, fileName: fileName);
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

  /// 导出待处理礼金清单到 Excel 文件。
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

  Future<ShareResult> shareFile(String path,
      {required Rect sharePositionOrigin}) async {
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
        return null; // 用户取消保存时按取消处理。
      } on PlatformException catch (e) {
        debugPrint('Export save error: $e');
        throw Exception('保存文件失败: ${e.message ?? e.code}');
      } finally {
        try {
          await tempFile.delete();
        } catch (_) {
          // 临时文件清理失败不应覆盖已经完成的导出结果。
        }
      }
    }

    // 桌面端和 iOS 通过系统文件选择器让用户选择保存位置。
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

        if (savedPath == null) return null; // 用户取消保存时按取消处理。
        return '已保存：$fileName';
      }

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: '保存导出文件',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [fileName.split('.').last],
      );

      if (outputFile == null) return null; // 用户取消保存时按取消处理。

      final file = File(outputFile);
      await file.writeAsBytes(bytes, flush: true);
      return outputFile;
    } catch (e) {
      debugPrint('Export save error: $e');
      throw Exception('保存文件失败: $e');
    }
  }

  // ==================== 导入 ====================

  /// 仅供明确确认后的程序调用；交互入口使用恢复页预检。
  Future<ImportResult> importFromJson(String filePath) async {
    final service = BackupService();
    final plan = await service.preview(await service.readPath(filePath));
    await service.apply(plan);
    return ImportResult(
        insertedGuests: plan.newGuests, insertedGifts: plan.newGifts);
  }

  /// 收集并校验所有有效行，再将联系人和礼金一次性提交；行级错误会返回给调用方。
  Future<ImportResult> importFromExcel(String filePath) async {
    final errors = <String>[];
    final giftsToInsert = <Gift>[];
    final guestsForGifts = <Guest>[];

    try {
      final contacts = await _storage.getAllGuests();
      final existingGifts = await _storage.getAllGifts();
      final contactsByName = <String, List<Guest>>{};
      for (final contact in contacts) {
        contactsByName.putIfAbsent(contact.name, () => []).add(contact);
      }
      final stagedContacts = <String, Guest>{};
      final seenGiftKeys = existingGifts.map(_giftDuplicateKey).toSet();
      final bytes = await File(filePath).readAsBytes();
      final excel = Excel.decodeBytes(bytes);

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
            if (!amountVal.isFinite ||
                amountVal <= 0 ||
                amountVal > 999999999.99 ||
                !hasCentPrecision(amountVal)) {
              errors.add('第${rowIndex + 1}行: 金额必须大于0、最多保留两位小数且不超过999999999.99');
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

            // 优先复用已存在联系人；本次导入中新建的同名联系人也共用稳定身份。
            final matches = contactsByName[nameVal] ?? const <Guest>[];
            if (matches.length > 1) {
              errors.add('第${rowIndex + 1}行: 同名联系人不唯一，请先在联系人页核对');
              continue;
            }
            final guest = matches.isNotEmpty
                ? matches.single
                : stagedContacts.putIfAbsent(
                    nameVal,
                    () => Guest(
                      stableId: newStableId(),
                      name: nameVal,
                      relationship: relationVal,
                    ),
                  );

            final giftKey = _giftDuplicateKey(
              Gift(
                guestId: guest.id ?? 0,
                amount: amountVal,
                isReceived: isReceived,
                eventType: eventVal,
                date: dateVal,
              ),
              guestStableId: guest.id == null ? guest.stableId : null,
            );
            final isDuplicate = seenGiftKeys.contains(giftKey);

            if (isDuplicate) {
              errors.add(
                  '第${rowIndex + 1}行: 检测到重复数据，已跳过 ($nameVal, ¥$amountVal, ${_dateFormat.format(dateVal)})');
              continue;
            }

            // 先暂存有效行，解析结束后一次提交联系人和记录。
            final gift = Gift(
              guestId: guest.id ?? 0,
              amount: amountVal,
              isReceived: isReceived,
              eventType: eventVal,
              date: dateVal,
              note: noteVal.isNotEmpty ? noteVal : null,
            );

            giftsToInsert.add(gift);
            guestsForGifts.add(guest);
            seenGiftKeys.add(giftKey);
          } catch (e) {
            errors.add('第${rowIndex + 1}行解析失败: $e');
            continue;
          }
        }
      }
    } catch (e) {
      throw Exception('Excel读取失败: $e');
    }

    // 跨平台实现均以事务或完整快照提交；失败时不留下联系人或记录半成品。
    final newGifts = giftsToInsert.isEmpty
        ? 0
        : await _storage.insertGiftEntries(giftsToInsert, guestsForGifts);
    final newGuests = guestsForGifts
        .where((guest) => guest.id == null)
        .map((guest) => guest.stableId)
        .toSet()
        .length;

    return ImportResult(
        insertedGuests: newGuests, insertedGifts: newGifts, errors: errors);
  }

  String _giftDuplicateKey(Gift gift, {String? guestStableId}) => [
        guestStableId == null ? 'id:${gift.guestId}' : 'stable:$guestStableId',
        gift.amount,
        gift.isReceived,
        gift.date.year,
        gift.date.month,
        gift.date.day,
      ].join('|');

  // ==================== 表格字段解析辅助方法 ====================

  /// 将单元格转换为文本；空单元格返回调用方提供的默认值。
  String _getCellValue(Data? data, {String defaultVal = ''}) {
    if (data == null || data.value == null) return defaultVal;
    final cell = data.value;
    return cell.toString();
  }

  /// 读取数值或数字文本；无法解析时返回 0，由行校验报告金额错误。
  double _getDoubleValue(Data? data) {
    if (data == null || data.value == null) return 0.0;
    final cell = data.value;
    if (cell is DoubleCellValue) return cell.value;
    if (cell is IntCellValue) return cell.value.toDouble();
    if (cell is TextCellValue) {
      return double.tryParse(cell.value.toString()) ?? 0.0;
    }
    return 0.0;
  }

  /// 空日期按今天处理；非空但格式错误时抛出行级错误，避免错误造日期。
  DateTime _getDateValue(Data? data) {
    if (data == null || data.value == null) return DateTime.now();
    final cell = data.value;

    if (cell is DateCellValue) {
      return DateTime(cell.year, cell.month, cell.day, 0, 0);
    }
    if (cell is TextCellValue) {
      final value = cell.value.toString().trim();
      if (value.isEmpty) return DateTime.now();
      return DateTime.tryParse(value) ??
          (throw FormatException('日期格式无效: $value'));
    }
    throw const FormatException('日期单元格格式无效');
  }
}

extension ListGetOrNull<T> on List<T> {
  T? elementAtOrNull(int index) {
    if (index >= 0 && index < length) return this[index];
    return null;
  }
}
