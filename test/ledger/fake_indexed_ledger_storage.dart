import 'package:gift_ledger/services/ledger/web_indexed_storage_api.dart';

class FakeIndexedLedgerStorage implements WebIndexedLedgerStorage {
  WebLedgerMetadata _metadata = WebLedgerMetadata.fromMap(null);
  int readAllCallCount = 0;
  int scanGiftsCallCount = 0;
  Future<void> Function(void Function(Map<String, dynamic>))? scanGiftsHandler;
  final readAllCollections = <String>[];
  Map<String, List<Map<String, dynamic>>> _rows = {
    for (final collection in webLedgerCollections) collection: [],
  };

  @override
  Future<void> open() async {}

  @override
  Future<WebLedgerMetadata> readMetadata() async => _metadata;

  @override
  Future<List<Map<String, dynamic>>> readAll(String collection) async {
    readAllCallCount++;
    readAllCollections.add(collection);
    return List<Map<String, dynamic>>.from(_rows[collection]!);
  }

  @override
  Future<Map<String, dynamic>?> readById(String collection, int id) async =>
      _rows[collection]!.where((row) => row['id'] == id).firstOrNull;

  @override
  Future<List<Map<String, dynamic>>> readByIndex(
      String collection, String index, Object key) async {
    final field = switch (index) {
      'byGuestId' => 'guestId',
      'byEventBookId' => 'eventBookId',
      'byRelatedRecordId' => 'relatedRecordId',
      'byStableId' => 'stableId',
      'byName' => 'name',
      'byEventType' => 'eventType',
      'byIsReceived' => 'isReceived',
      _ => index,
    };
    return _rows[collection]!.where((row) => row[field] == key).toList();
  }

  @override
  Future<void> scanGifts(void Function(Map<String, dynamic> row) visit) async {
    scanGiftsCallCount++;
    final handler = scanGiftsHandler;
    if (handler != null) {
      await handler(visit);
      return;
    }
    scanGiftsImmediately(visit);
  }

  Future<void> scanGiftsImmediately(
      void Function(Map<String, dynamic> row) visit) async {
    final rows = _rows['gifts']!.toList()
      ..sort((a, b) {
        final dateOrder = (b['date'] as String).compareTo(a['date'] as String);
        return dateOrder != 0
            ? dateOrder
            : (b['id'] as int).compareTo(a['id'] as int);
      });
    for (final row in rows) {
      visit(Map<String, dynamic>.from(row));
    }
  }

  @override
  Future<List<Map<String, dynamic>>> readRecentGifts(int limit) async =>
      (_rows['gifts']!.toList()
            ..sort((a, b) {
              final dateOrder =
                  (b['date'] as String).compareTo(a['date'] as String);
              return dateOrder != 0
                  ? dateOrder
                  : (b['id'] as int).compareTo(a['id'] as int);
            }))
          .take(limit)
          .toList();

  @override
  Future<WebGiftPage> readGiftPage(WebGiftPageQuery query) async {
    final matches = _rows['gifts']!.where((row) {
      if (query.isReceived != null &&
          (row['isReceived'] == 1) != query.isReceived) {
        return false;
      }
      if (query.eventType != null && row['eventType'] != query.eventType) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final dateOrder = (b['date'] as String).compareTo(a['date'] as String);
        return dateOrder != 0
            ? dateOrder
            : (b['id'] as int).compareTo(a['id'] as int);
      });
    final start = query.offset.clamp(0, matches.length);
    final end = (start + query.limit).clamp(start, matches.length);
    final rows = matches.sublist(start, end);
    return WebGiftPage(
      rows: rows,
      totalCount: query.includeSummary ? matches.length : 0,
      totalAmount: query.includeSummary
          ? matches.fold<double>(
              0, (total, row) => total + (row['amount'] as num).toDouble())
          : 0,
    );
  }

  @override
  Future<void> importSnapshot(Map<String, dynamic> snapshot,
      {required int expectedRevision}) async {
    if (_metadata.revision != expectedRevision) {
      throw StateError('revision changed');
    }
    final nextRows = {
      for (final collection in webLedgerCollections)
        collection: (snapshot[collection] as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .toList(),
    };
    _rows = nextRows;
    _metadata = WebLedgerMetadata(
      revision: _metadata.revision + 1,
      migrationComplete: true,
      nextIds: Map<String, int>.from(snapshot['nextIds'] as Map),
    );
  }

  @override
  Future<void> applyChanges({
    required int expectedRevision,
    required Map<String, List<Map<String, dynamic>>> upserts,
    required Map<String, List<int>> deletes,
    required Map<String, int> nextIds,
  }) async {
    if (_metadata.revision != expectedRevision) {
      throw StateError('revision changed');
    }
    final changed = {
      for (final entry in _rows.entries)
        entry.key: List<Map<String, dynamic>>.from(entry.value),
    };
    for (final collection in webLedgerCollections) {
      final removed = (deletes[collection] ?? const <int>[]).toSet();
      changed[collection]!.removeWhere((row) => removed.contains(row['id']));
      for (final row in upserts[collection] ?? const <Map<String, dynamic>>[]) {
        changed[collection]!.removeWhere((old) => old['id'] == row['id']);
        changed[collection]!.add(Map<String, dynamic>.from(row));
      }
    }
    _rows = changed;
    _metadata = WebLedgerMetadata(
      revision: _metadata.revision + 1,
      migrationComplete: true,
      nextIds: Map<String, int>.from(nextIds),
    );
  }
}
