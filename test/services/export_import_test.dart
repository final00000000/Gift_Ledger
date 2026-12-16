import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temporaryDirectory;
  late _FakeExportStorage storage;

  setUp(() async {
    temporaryDirectory =
        await Directory.systemTemp.createTemp('gift-ledger-excel-import-');
    storage = _FakeExportStorage();
  });

  tearDown(() async {
    await temporaryDirectory.delete(recursive: true);
  });

  test('校验行并将有效礼金及联系人一次性提交', () async {
    final path = await _writeWorkbook(temporaryDirectory, [
      _row('张三', 100, '2026-02-01'),
      _row('张三', 100, '2026-02-01'), // 与第一行重复，应跳过。
      _row('张三', 150, '2026-02-02'),
      _row('张三', 200, '不是日期'), // 格式错误，不能悄悄替换成今天。
      _row('李四', 300, '2026-02-03'),
      _rowWithAmount('王五', TextCellValue('NaN'), '2026-02-04'),
    ]);

    final result = await ExportService(storage: storage).importFromExcel(path);

    expect(result.insertedGuests, 2);
    expect(result.insertedGifts, 3);
    expect(result.errors, hasLength(3));
    expect(storage.commitCount, 1);
    expect(storage.gifts, hasLength(3));
    expect(storage.guests, hasLength(2));
    expect(storage.submittedGuests[0].stableId,
        storage.submittedGuests[1].stableId);
    expect(storage.gifts.last.date, DateTime(2026, 2, 3));
  });

  test('批量提交失败时把失败交给调用方，不逐条保留部分记录', () async {
    storage.failOnCommit = true;
    final path = await _writeWorkbook(temporaryDirectory, [
      _row('张三', 100, '2026-02-01'),
      _row('李四', 200, '2026-02-02'),
    ]);

    await expectLater(
      ExportService(storage: storage).importFromExcel(path),
      throwsStateError,
    );
    expect(storage.commitCount, 1);
    expect(storage.gifts, isEmpty);
    expect(storage.guests, isEmpty);
  });

  test('Excel导入拒绝超过分精度的金额并保留有效分值', () async {
    final path = await _writeWorkbook(temporaryDirectory, [
      _row('张三', 0.29, '2026-02-01'),
      _row('李四', 120.001, '2026-02-02'),
    ]);

    final result = await ExportService(storage: storage).importFromExcel(path);

    expect(result.insertedGifts, 1);
    expect(result.errors, hasLength(1));
    expect(result.errors.single, contains('两位小数'));
    expect(storage.gifts.single.amount, 0.29);
    expect(storage.guests.map((guest) => guest.name), ['张三']);
  });
}

Future<String> _writeWorkbook(
  Directory directory,
  List<List<CellValue>> rows,
) async {
  final workbook = Excel.createExcel();
  final sheet = workbook['Sheet1'];
  sheet.appendRow([
    TextCellValue('姓名'),
    TextCellValue('关系'),
    TextCellValue('类型'),
    TextCellValue('事由'),
    TextCellValue('金额'),
    TextCellValue('日期'),
    TextCellValue('备注'),
  ]);
  for (final row in rows) {
    sheet.appendRow(row);
  }
  final bytes = workbook.encode();
  if (bytes == null) throw StateError('测试工作簿编码失败');
  final file = File('${directory.path}/import.xlsx');
  await file.writeAsBytes(bytes);
  return file.path;
}

List<CellValue> _row(String name, double amount, String date) =>
    _rowWithAmount(name, DoubleCellValue(amount), date);

List<CellValue> _rowWithAmount(
  String name,
  CellValue amount,
  String date,
) =>
    [
      TextCellValue(name),
      TextCellValue('朋友'),
      TextCellValue('收礼'),
      TextCellValue('婚礼'),
      amount,
      TextCellValue(date),
      TextCellValue(''),
    ];

class _FakeExportStorage implements ExportStorage {
  final guests = <Guest>[];
  final gifts = <Gift>[];
  List<Guest> submittedGuests = const [];
  bool failOnCommit = false;
  int commitCount = 0;

  @override
  Future<List<Guest>> getAllGuests() async => List.of(guests);

  @override
  Future<List<Gift>> getAllGifts() async => List.of(gifts);

  @override
  Future<List<EventBook>> getAllEventBooks() async => const [];

  @override
  Future<int> insertGiftEntries(
      List<Gift> entries, List<Guest> contacts) async {
    commitCount++;
    if (failOnCommit) throw StateError('事务失败');
    submittedGuests = List.of(contacts);
    gifts.addAll(entries);
    guests.addAll({
      for (final guest in contacts)
        if (guest.id == null) guest.stableId!: guest,
    }.values);
    return entries.length;
  }
}
