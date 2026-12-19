import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/excel_export.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/export_service.dart';

void main() {
  test('同一导出快照按年份和礼簿筛选，生成文件不重复读取账本', () async {
    final storage = _InMemoryExportStorage();
    final service = ExportService(storage: storage);
    final snapshot = await service.loadExcelExportSnapshot();

    expect(snapshot.options.years, [2026, 2025]);
    expect(storage.guestReads, 0);
    expect(storage.giftReads, 1);
    expect(storage.bookReads, 1);

    final bytes = await service.buildExcelBytes(
      snapshot: snapshot,
      filter: const ExcelExportFilter(year: 2025, eventBookId: 10),
    );

    final rows = Excel.decodeBytes(bytes).tables.values.first.rows;
    expect(rows, hasLength(2));
    expect(rows[1][0]!.value.toString(), '张三');
    expect(rows[1][3]!.value.toString(), '婚礼');
    expect(num.parse(rows[1][4]!.value.toString()), 100);
    expect(storage.guestReads, 1);
    expect(storage.giftReads, 1);
    expect(storage.bookReads, 1);
  });

  test('筛选结果为空时抛出空结果异常且仍复用已加载快照', () async {
    final storage = _InMemoryExportStorage();
    final service = ExportService(storage: storage);
    final snapshot = await service.loadExcelExportSnapshot();

    await expectLater(
      service.buildExcelBytes(
        snapshot: snapshot,
        filter: const ExcelExportFilter(year: 2024),
      ),
      throwsA(isA<EmptyExcelExportException>()),
    );

    expect(storage.guestReads, 0);
    expect(storage.giftReads, 1);
    expect(storage.bookReads, 1);
  });

  test('独立生成工作簿时自动加载一次筛选快照', () async {
    final storage = _InMemoryExportStorage();
    final service = ExportService(storage: storage);

    final bytes = await service.buildExcelBytes(
      filter: const ExcelExportFilter(year: 2025, eventBookId: 10),
    );

    expect(Excel.decodeBytes(bytes).tables.values.first.rows, hasLength(2));
    expect(storage.guestReads, 1);
    expect(storage.giftReads, 1);
    expect(storage.bookReads, 1);
  });
}

class _InMemoryExportStorage implements ExportStorage {
  int guestReads = 0;
  int giftReads = 0;
  int bookReads = 0;

  final _guests = [Guest(id: 1, name: '张三', relationship: '朋友')];
  final _gifts = [
    Gift(
      guestId: 1,
      eventBookId: 10,
      amount: 100,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2025, 4, 1),
    ),
    Gift(
      guestId: 1,
      eventBookId: 11,
      amount: 200,
      isReceived: true,
      eventType: '生日',
      date: DateTime(2025, 5, 1),
    ),
    Gift(
      guestId: 1,
      eventBookId: 10,
      amount: 300,
      isReceived: false,
      eventType: '乔迁',
      date: DateTime(2026, 6, 1),
    ),
  ];
  final _books = [
    EventBook(id: 10, name: '婚礼礼簿', type: '婚礼', date: DateTime(2025)),
    EventBook(id: 11, name: '生日礼簿', type: '生日', date: DateTime(2025, 5)),
  ];

  @override
  Future<List<Guest>> getAllGuests() async {
    guestReads++;
    return _guests;
  }

  @override
  Future<List<Gift>> getAllGifts() async {
    giftReads++;
    return _gifts;
  }

  @override
  Future<List<EventBook>> getAllEventBooks() async {
    bookReads++;
    return _books;
  }

  @override
  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests) async =>
      0;
}
