@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/ledger/web_indexed_storage_api.dart';
import 'package:gift_ledger/services/ledger/web_indexed_storage_browser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BrowserWebIndexedLedgerStorage storage;

  setUp(() async {
    storage = BrowserWebIndexedLedgerStorage();
    await storage.open();
    final metadata = await storage.readMetadata();
    await storage.importSnapshot({
      'guests': <Map<String, dynamic>>[],
      'eventBooks': <Map<String, dynamic>>[],
      'gifts': [
        for (var id = 1; id <= 5; id++)
          {
            'id': id,
            'stableId': 'browser-page-$id',
            'guestId': 1,
            'amount': id * 100,
            'isReceived': 1,
            'eventType': id.isEven ? '生日' : '婚礼',
            'eventBookId': null,
            'date': DateTime(2026, 1, id).toIso8601String(),
            'note': null,
          },
      ],
      'nextIds': {'guests': 1, 'eventBooks': 1, 'gifts': 6},
    }, expectedRevision: metadata.revision);
  });

  tearDown(() async {
    final metadata = await storage.readMetadata();
    await storage.importSnapshot({
      'guests': <Map<String, dynamic>>[],
      'eventBooks': <Map<String, dynamic>>[],
      'gifts': <Map<String, dynamic>>[],
      'nextIds': {'guests': 1, 'eventBooks': 1, 'gifts': 1},
    }, expectedRevision: metadata.revision);
  });

  test('直接跳过无筛选分页偏移后仍返回日期和ID倒序切片', () async {
    final page = await storage.readGiftPage(const WebGiftPageQuery(
      offset: 2,
      limit: 2,
      includeSummary: false,
    ));

    expect(page.rows.map((row) => row['id']), [3, 2]);
    expect(page.totalCount, 0);
    expect(page.totalAmount, 0);
  });

  test('无筛选分页偏移为一时从第二条记录开始', () async {
    final page = await storage.readGiftPage(const WebGiftPageQuery(
      offset: 1,
      limit: 2,
      includeSummary: false,
    ));

    expect(page.rows.map((row) => row['id']), [4, 3]);
  });

  test('超过末尾偏移返回空页', () async {
    final page = await storage.readGiftPage(const WebGiftPageQuery(
      offset: 5,
      limit: 2,
      includeSummary: false,
    ));

    expect(page.rows, isEmpty);
  });

  test('包含筛选条件时仍按匹配记录计算偏移', () async {
    final page = await storage.readGiftPage(const WebGiftPageQuery(
      offset: 1,
      limit: 2,
      eventType: '婚礼',
      includeSummary: false,
    ));

    expect(page.rows.map((row) => row['id']), [3, 1]);
  });
}
