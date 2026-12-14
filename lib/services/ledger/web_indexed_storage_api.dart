const webLedgerCollections = ['guests', 'eventBooks', 'gifts'];

class WebLedgerMetadata {
  const WebLedgerMetadata({
    required this.revision,
    required this.migrationComplete,
    required this.nextIds,
  });

  final int revision;
  final bool migrationComplete;
  final Map<String, int> nextIds;

  factory WebLedgerMetadata.fromMap(Map<String, dynamic>? value) {
    final ids = value?['nextIds'];
    return WebLedgerMetadata(
      revision: value?['revision'] as int? ?? 0,
      migrationComplete: value?['migrationComplete'] == true,
      nextIds: {
        for (final collection in webLedgerCollections)
          collection: ids is Map ? ids[collection] as int? ?? 1 : 1,
      },
    );
  }
}

class WebGiftPageQuery {
  const WebGiftPageQuery({
    this.offset = 0,
    this.limit = 80,
    this.isReceived,
    this.eventType,
    this.guestNames = const {},
    this.searchQuery = '',
    this.includeSummary = true,
  });

  final int offset;
  final int limit;
  final bool? isReceived;
  final String? eventType;
  final Map<int, String> guestNames;
  final String searchQuery;
  final bool includeSummary;
}

class WebGiftPage {
  const WebGiftPage({
    required this.rows,
    required this.totalCount,
    required this.totalAmount,
  });

  final List<Map<String, dynamic>> rows;
  final int totalCount;
  final double totalAmount;
}

abstract interface class WebIndexedLedgerStorage {
  Future<void> open();
  Future<WebLedgerMetadata> readMetadata();
  Future<List<Map<String, dynamic>>> readAll(String collection);
  Future<Map<String, dynamic>?> readById(String collection, int id);
  Future<List<Map<String, dynamic>>> readByIndex(
      String collection, String index, Object key);
  Future<List<Map<String, dynamic>>> readRecentGifts(int limit);
  Future<void> scanGifts(void Function(Map<String, dynamic> row) visit);
  Future<WebGiftPage> readGiftPage(WebGiftPageQuery query);
  Future<void> importSnapshot(Map<String, dynamic> snapshot,
      {required int expectedRevision});
  Future<void> applyChanges({
    required int expectedRevision,
    required Map<String, List<Map<String, dynamic>>> upserts,
    required Map<String, List<int>> deletes,
    required Map<String, int> nextIds,
  });
}
