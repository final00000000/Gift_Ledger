import 'web_indexed_storage_api.dart';

WebIndexedLedgerStorage createWebIndexedLedgerStorage() =>
    _UnsupportedWebIndexedLedgerStorage();

class _UnsupportedWebIndexedLedgerStorage implements WebIndexedLedgerStorage {
  StateError _unsupported() =>
      StateError('IndexedDB 仅可在浏览器中使用，账本未写入');

  @override
  Future<void> open() async => throw _unsupported();

  @override
  Future<WebLedgerMetadata> readMetadata() async => throw _unsupported();

  @override
  Future<List<Map<String, dynamic>>> readAll(String collection) async =>
      throw _unsupported();

  @override
  Future<Map<String, dynamic>?> readById(String collection, int id) async =>
      throw _unsupported();

  @override
  Future<List<Map<String, dynamic>>> readByIndex(
          String collection, String index, Object key) async =>
      throw _unsupported();

  @override
  Future<List<Map<String, dynamic>>> readRecentGifts(int limit) async =>
      throw _unsupported();

  @override
  Future<void> scanGifts(void Function(Map<String, dynamic> row) visit) async =>
      throw _unsupported();

  @override
  Future<WebGiftPage> readGiftPage(WebGiftPageQuery query) async =>
      throw _unsupported();

  @override
  Future<void> importSnapshot(Map<String, dynamic> snapshot,
          {required int expectedRevision}) async =>
      throw _unsupported();

  @override
  Future<void> applyChanges({
    required int expectedRevision,
    required Map<String, List<Map<String, dynamic>>> upserts,
    required Map<String, List<int>> deletes,
    required Map<String, int> nextIds,
  }) async =>
      throw _unsupported();
}
