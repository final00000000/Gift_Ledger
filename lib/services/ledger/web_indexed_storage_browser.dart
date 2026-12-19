import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'web_indexed_storage_api.dart';

const _databaseName = 'gift-ledger-records';
const _databaseVersion = 1;
const _metadataStore = 'metadata';

WebIndexedLedgerStorage createWebIndexedLedgerStorage() =>
    BrowserWebIndexedLedgerStorage();

/// 浏览器账本按记录存储，普通提交只写入发生变化的记录。
class BrowserWebIndexedLedgerStorage implements WebIndexedLedgerStorage {
  web.IDBDatabase? _database;

  web.IDBDatabase get _db => _database ?? (throw StateError('IndexedDB 尚未初始化'));

  @override
  Future<void> open() async {
    if (_database != null) return;
    if (!web.window.isSecureContext) {
      throw StateError('浏览器存储需要 HTTPS 或 localhost 安全上下文');
    }

    final request = web.window.indexedDB.open(_databaseName, _databaseVersion);
    request.onupgradeneeded = ((web.Event _) {
      final database = request.result as web.IDBDatabase;
      if (!database.objectStoreNames.contains('guests')) {
        final store = database.createObjectStore(
          'guests',
          web.IDBObjectStoreParameters(
              keyPath: 'id'.toJS, autoIncrement: false),
        );
        store.createIndex('byStableId', 'stableId'.toJS,
            web.IDBIndexParameters(unique: true, multiEntry: false));
        store.createIndex('byName', 'name'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
      }
      if (!database.objectStoreNames.contains('eventBooks')) {
        final store = database.createObjectStore(
          'eventBooks',
          web.IDBObjectStoreParameters(
              keyPath: 'id'.toJS, autoIncrement: false),
        );
        store.createIndex('byStableId', 'stableId'.toJS,
            web.IDBIndexParameters(unique: true, multiEntry: false));
        store.createIndex('byDate', 'date'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
      }
      if (!database.objectStoreNames.contains('gifts')) {
        final store = database.createObjectStore(
          'gifts',
          web.IDBObjectStoreParameters(
              keyPath: 'id'.toJS, autoIncrement: false),
        );
        store.createIndex('byStableId', 'stableId'.toJS,
            web.IDBIndexParameters(unique: true, multiEntry: false));
        store.createIndex('byGuestId', 'guestId'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
        store.createIndex('byEventBookId', 'eventBookId'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
        store.createIndex('byEventType', 'eventType'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
        store.createIndex('byIsReceived', 'isReceived'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
        store.createIndex('byDateId', ['date'.toJS, 'id'.toJS].toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
        store.createIndex('byRelatedRecordId', 'relatedRecordId'.toJS,
            web.IDBIndexParameters(unique: false, multiEntry: false));
      }
      if (!database.objectStoreNames.contains(_metadataStore)) {
        database.createObjectStore(
          _metadataStore,
          web.IDBObjectStoreParameters(
              keyPath: 'key'.toJS, autoIncrement: false),
        );
      }
    }).toJS;

    final completer = Completer<web.IDBDatabase>();
    request.onsuccess = ((web.Event _) {
      final database = request.result as web.IDBDatabase;
      if (completer.isCompleted) {
        // onblocked 已向调用方返回失败后，晚到的成功连接不能再重复完成 Future。
        database.close();
        return;
      }
      database.onversionchange = ((web.Event _) => database.close()).toJS;
      _database = database;
      completer.complete(database);
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
            StateError(request.error?.message ?? '打开 IndexedDB 失败，请检查浏览器存储权限'));
      }
    }).toJS;
    request.onblocked = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('其他标签页阻止了 IndexedDB 升级，请关闭旧标签页后重试'));
      }
    }).toJS;
    await completer.future;
  }

  @override
  Future<WebLedgerMetadata> readMetadata() async {
    final transaction = _transaction([_metadataStore], 'readonly');
    final request = transaction.objectStore(_metadataStore).get('state'.toJS);
    var result = WebLedgerMetadata.fromMap(null);
    request.onsuccess = ((web.Event _) {
      final value = _asMap(request.result);
      if (value != null) result = WebLedgerMetadata.fromMap(value);
    }).toJS;
    await _waitForTransaction(transaction);
    return result;
  }

  @override
  Future<List<Map<String, dynamic>>> readAll(String collection) async {
    _checkCollection(collection);
    final transaction = _transaction([collection], 'readonly');
    final request = transaction.objectStore(collection).getAll();
    var rows = <Map<String, dynamic>>[];
    request.onsuccess = ((web.Event _) {
      rows = _asRows(request.result);
    }).toJS;
    await _waitForTransaction(transaction);
    return rows;
  }

  @override
  Future<Map<String, dynamic>?> readById(String collection, int id) async {
    _checkCollection(collection);
    final transaction = _transaction([collection], 'readonly');
    final request = transaction.objectStore(collection).get(id.toJS);
    Map<String, dynamic>? row;
    request.onsuccess = ((web.Event _) {
      row = _asMap(request.result);
    }).toJS;
    await _waitForTransaction(transaction);
    return row;
  }

  @override
  Future<List<Map<String, dynamic>>> readByIndex(
      String collection, String index, Object key) async {
    _checkCollection(collection);
    _checkIndex(collection, index);
    final transaction = _transaction([collection], 'readonly');
    final request =
        transaction.objectStore(collection).index(index).getAll(_toJs(key));
    var rows = <Map<String, dynamic>>[];
    request.onsuccess = ((web.Event _) {
      rows = _asRows(request.result);
    }).toJS;
    await _waitForTransaction(transaction);
    return rows;
  }

  @override
  Future<List<Map<String, dynamic>>> readRecentGifts(int limit) async {
    final transaction = _transaction(['gifts'], 'readonly');
    final request = transaction
        .objectStore('gifts')
        .index('byDateId')
        .openCursor(null, 'prev');
    final rows = <Map<String, dynamic>>[];
    final boundedLimit = limit.clamp(0, 200);
    request.onsuccess = ((web.Event _) {
      final result = request.result;
      if (result == null || rows.length >= boundedLimit) return;
      final cursor = result as web.IDBCursorWithValue;
      final row = _asMap(cursor.value);
      if (row != null) rows.add(row);
      if (rows.length < boundedLimit) cursor.continue_();
    }).toJS;
    await _waitForTransaction(transaction);
    return rows;
  }

  @override
  Future<void> scanGifts(void Function(Map<String, dynamic> row) visit) async {
    final transaction = _transaction(['gifts'], 'readonly');
    final request = transaction
        .objectStore('gifts')
        .index('byDateId')
        .openCursor(null, 'prev');
    Object? callbackError;
    StackTrace? callbackStack;
    request.onsuccess = ((web.Event _) {
      final result = request.result;
      if (result == null || callbackError != null) return;
      final cursor = result as web.IDBCursorWithValue;
      try {
        final row = _asMap(cursor.value);
        if (row != null) visit(row);
        cursor.continue_();
      } catch (error, stack) {
        callbackError = error;
        callbackStack = stack;
        transaction.abort();
      }
    }).toJS;
    try {
      await _waitForTransaction(transaction);
    } catch (_) {
      if (callbackError != null) {
        Error.throwWithStackTrace(callbackError!, callbackStack!);
      }
      rethrow;
    }
  }

  @override
  Future<WebGiftPage> readGiftPage(WebGiftPageQuery query) async {
    final transaction = _transaction(['gifts'], 'readonly');
    final request = transaction
        .objectStore('gifts')
        .index('byDateId')
        .openCursor(null, 'prev');
    final rows = <Map<String, dynamic>>[];
    var totalCount = 0;
    var totalAmount = 0.0;
    WebGiftPage? page;
    final offset = query.offset < 0 ? 0 : query.offset;
    final limit = query.limit.clamp(1, 200);
    final search = query.searchQuery.trim().toLowerCase();
    final canAdvanceOffset = query.includeSummary == false &&
        query.isReceived == null &&
        query.eventType == null &&
        search.isEmpty &&
        offset > 0 &&
        offset <= 0xffffffff;
    var offsetAdvanced = !canAdvanceOffset;
    var matchedCount = 0;

    void finish() {
      page = WebGiftPage(
        rows: List<Map<String, dynamic>>.unmodifiable(rows),
        totalCount: query.includeSummary ? totalCount : 0,
        totalAmount: query.includeSummary ? totalAmount : 0,
      );
    }

    request.onsuccess = ((web.Event _) {
      final result = request.result;
      if (result == null) {
        finish();
        return;
      }
      final cursor = result as web.IDBCursorWithValue;
      if (!offsetAdvanced) {
        offsetAdvanced = true;
        cursor.advance(offset);
        return;
      }
      final row = _asMap(cursor.value);
      if (row != null && _matchesGift(row, query, search)) {
        final matchIndex = matchedCount++;
        if (query.includeSummary) {
          totalCount++;
          totalAmount += (row['amount'] as num?)?.toDouble() ?? 0;
        }
        if ((canAdvanceOffset || matchIndex >= offset) && rows.length < limit) {
          rows.add(row);
        }
      }
      if (!query.includeSummary && rows.length >= limit) {
        finish();
        return;
      }
      cursor.continue_();
    }).toJS;

    await _waitForTransaction(transaction);
    return page ?? const WebGiftPage(rows: [], totalCount: 0, totalAmount: 0);
  }

  bool _matchesGift(
    Map<String, dynamic> row,
    WebGiftPageQuery query,
    String search,
  ) {
    if (query.isReceived != null &&
        (row['isReceived'] == 1 || row['isReceived'] == true) !=
            query.isReceived) {
      return false;
    }
    if (query.eventType != null && row['eventType'] != query.eventType) {
      return false;
    }
    if (search.isEmpty) return true;
    final guestName = query.guestNames[row['guestId']]?.toLowerCase() ?? '';
    final note = (row['note'] as String? ?? '').toLowerCase();
    return guestName.contains(search) || note.contains(search);
  }

  @override
  Future<void> importSnapshot(Map<String, dynamic> snapshot,
      {required int expectedRevision}) async {
    final transaction = _transaction(
      [...webLedgerCollections, _metadataStore],
      'readwrite',
    );
    final metadata = transaction.objectStore(_metadataStore);
    final read = metadata.get('state'.toJS);
    read.onsuccess = ((web.Event _) {
      final current = WebLedgerMetadata.fromMap(_asMap(read.result));
      if (current.revision != expectedRevision) {
        transaction.abort();
        return;
      }
      for (final collection in webLedgerCollections) {
        final store = transaction.objectStore(collection);
        store.clear();
        for (final row in snapshot[collection] as List) {
          store.put(_toJs(row));
        }
      }
      metadata.put(_toJs({
        'key': 'state',
        'revision': current.revision + 1,
        'migrationComplete': true,
        'nextIds': Map<String, int>.from(snapshot['nextIds'] as Map),
      }));
    }).toJS;
    await _waitForTransaction(transaction);
  }

  @override
  Future<void> applyChanges({
    required int expectedRevision,
    required Map<String, List<Map<String, dynamic>>> upserts,
    required Map<String, List<int>> deletes,
    required Map<String, int> nextIds,
  }) async {
    final transaction = _transaction(
      [...webLedgerCollections, _metadataStore],
      'readwrite',
    );
    final metadata = transaction.objectStore(_metadataStore);
    final read = metadata.get('state'.toJS);
    read.onsuccess = ((web.Event _) {
      final current = WebLedgerMetadata.fromMap(_asMap(read.result));
      if (current.revision != expectedRevision) {
        transaction.abort();
        return;
      }
      for (final collection in webLedgerCollections) {
        final store = transaction.objectStore(collection);
        for (final id in deletes[collection] ?? const <int>[]) {
          store.delete(id.toJS);
        }
        for (final row in upserts[collection] ?? const []) {
          store.put(_toJs(row));
        }
      }
      metadata.put(_toJs({
        'key': 'state',
        'revision': current.revision + 1,
        'migrationComplete': current.migrationComplete,
        'nextIds': nextIds,
      }));
    }).toJS;
    await _waitForTransaction(transaction);
  }

  web.IDBTransaction _transaction(List<String> stores, String mode) {
    final names = stores.map((name) => name.toJS).toList().toJS;
    return _db.transaction(names, mode);
  }

  Future<void> _waitForTransaction(web.IDBTransaction transaction) {
    final completer = Completer<void>();
    transaction.oncomplete = ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    transaction.onabort = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
            StateError(transaction.error?.message ?? 'IndexedDB 事务已回滚，数据未变更'));
      }
    }).toJS;
    transaction.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(
            StateError(transaction.error?.message ?? 'IndexedDB 事务执行失败'));
      }
    }).toJS;
    return completer.future;
  }

  void _checkCollection(String collection) {
    if (!webLedgerCollections.contains(collection)) {
      throw ArgumentError.value(collection, 'collection', '未知账本集合');
    }
  }

  void _checkIndex(String collection, String index) {
    const indexes = {
      'guests': {'byStableId', 'byName'},
      'eventBooks': {'byStableId', 'byDate'},
      'gifts': {
        'byStableId',
        'byGuestId',
        'byEventBookId',
        'byEventType',
        'byIsReceived',
        'byDateId',
        'byRelatedRecordId',
      },
    };
    if (!(indexes[collection]?.contains(index) ?? false)) {
      throw ArgumentError.value(index, 'index', '未知账本索引');
    }
  }
}

JSAny? _toJs(Object? value) => value.jsify();

String? _stringify(JSAny? value) =>
    value == null ? null : _jsonStringify(value)?.toDart;

@JS('JSON.stringify')
external JSString? _jsonStringify(JSAny? value);

Map<String, dynamic>? _asMap(JSAny? value) {
  final json = _stringify(value);
  if (json == null || json == 'null') return null;
  return Map<String, dynamic>.from(jsonDecode(json) as Map);
}

List<Map<String, dynamic>> _asRows(JSAny? value) {
  final json = _stringify(value);
  if (json == null || json == 'null') return const [];
  return (jsonDecode(json) as List)
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList(growable: false);
}
