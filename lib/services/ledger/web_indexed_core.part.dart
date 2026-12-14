part of '../database_service_web_indexed.dart';

/// 管理 Web 持久层连接、缓存、revision 与原子提交。
mixin WebIndexedLedgerCore {
  SharedPreferences? _prefs;
  WebIndexedLedgerStorage? _indexed;
  int _revision = 0;
  Future<void>? _initializing;
  Future<void> _pendingWrite = Future.value();
  Map<String, int> _nextIds = {};
  List<Guest>? _cachedGuests;
  List<Gift>? _cachedGifts;
  bool _giftsCacheComplete = false;
  List<EventBook>? _cachedEventBooks;

  WebIndexedLedgerStorage? get _providedIndexedStorage;

  Future<void> _ensureInitialized() async {
    final current = _initializing;
    if (current != null) return current;
    final loading = withLedgerWriteLock(_load);
    _initializing = loading;
    try {
      await loading;
    } catch (_) {
      if (identical(_initializing, loading)) _initializing = null;
      rethrow;
    }
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    _indexed = _providedIndexedStorage ?? createWebIndexedLedgerStorage();
    await _indexed!.open();
    var metadata = await _indexed!.readMetadata();
    if (metadata.migrationComplete) {
      await _reloadCachesFromIndexed(metadata);
      return;
    }

    await _prefs!.reload();
    final saved = _prefs!.getString(NativeDatabaseService.snapshotKey);
    Map<String, dynamic> migration;
    var repairedLegacyLinks = 0;
    if (saved != null) {
      final oldSnapshot = Map<String, dynamic>.from(jsonDecode(saved) as Map);
      for (final collection in webLedgerCollections) {
        oldSnapshot[collection] =
            _stableIndexedRows(oldSnapshot[collection], collection);
      }
      migration = normalizeSnapshot(oldSnapshot);
    } else {
      List<Map<String, dynamic>> legacy(String key) {
        final text = _prefs!.getString(key);
        final list = text == null ? <dynamic>[] : jsonDecode(text) as List;
        return _stableIndexedRows(list, key);
      }

      final oldGifts = legacy('gifts');
      final validIds = oldGifts.map((gift) => gift['id']).toSet();
      final repairedGifts = oldGifts.map((gift) {
        if (gift['relatedRecordId'] != null &&
            (!validIds.contains(gift['relatedRecordId']) ||
                gift['relatedRecordId'] == gift['id'])) {
          repairedLegacyLinks++;
          return {...gift, 'relatedRecordId': null};
        }
        return gift;
      }).toList(growable: false);
      migration = normalizeSnapshot({
        'guests': legacy('guests'),
        'eventBooks': legacy('event_books'),
        'gifts': repairedGifts,
        'nextIds': {
          'guests': _prefs!.getInt('next_guest_id') ?? 1,
          'eventBooks': _prefs!.getInt('next_event_book_id') ?? 1,
          'gifts': _prefs!.getInt('next_gift_id') ?? 1,
        }
      });
    }
    // 完整迁移事务成功后才标记完成，失败时旧数据仍可重试。
    await _indexed!
        .importSnapshot(migration, expectedRevision: metadata.revision);
    if (repairedLegacyLinks > 0) {
      await _prefs!.setInt('ledger_v5_repaired_links', repairedLegacyLinks);
    }
    metadata = await _indexed!.readMetadata();
    await _reloadCachesFromIndexed(metadata);
  }

  Future<void> _reloadCachesFromIndexed([WebLedgerMetadata? known]) async {
    final indexed = _indexed!;
    final metadata = known ?? await indexed.readMetadata();
    if (!metadata.migrationComplete) throw StateError('浏览器账本尚未完成迁移');
    final results = await Future.wait<List<Map<String, dynamic>>>([
      indexed.readAll('guests'),
      indexed.readAll('eventBooks'),
      indexed.readRecentGifts(80),
    ]);
    _publish({
      'version': 3,
      'nextIds': metadata.nextIds,
      'guests': results[0],
      'eventBooks': results[1],
      'gifts': results[2],
    });
    _giftsCacheComplete = false;
    _revision = metadata.revision;
  }

  Future<void> _ensureSmallCachesCurrent() async {
    await _ensureInitialized();
    final metadata = await _indexed!.readMetadata();
    if (metadata.revision != _revision) {
      await _reloadCachesFromIndexed(metadata);
    }
  }

  Future<void> _ensureFullGiftCache() async {
    if (_giftsCacheComplete) return;
    final rows = await _indexed!.readAll('gifts');
    final snapshot = _snapshot()..['gifts'] = rows;
    _publish(snapshot);
    _giftsCacheComplete = true;
  }

  void _upsertRows<T>(List<T> cache, List<Map<String, dynamic>> rows,
      T Function(Map<String, dynamic>) decode) {
    for (final row in rows) {
      final id = row['id'];
      cache.removeWhere((item) => switch (item) {
            Guest guest => guest.id == id,
            EventBook book => book.id == id,
            _ => false,
          });
      cache.add(decode(row));
    }
  }

  Future<void> _applySmallCacheDelta<T>(
      _IndexedChange<T> change, WebLedgerMetadata previous) async {
    for (final id in change.deletes['guests'] ?? const <int>[]) {
      _cachedGuests!.removeWhere((row) => row.id == id);
    }
    for (final id in change.deletes['eventBooks'] ?? const <int>[]) {
      _cachedEventBooks!.removeWhere((row) => row.id == id);
    }
    _upsertRows(
        _cachedGuests!, change.upserts['guests'] ?? const [], Guest.fromMap);
    _upsertRows(_cachedEventBooks!, change.upserts['eventBooks'] ?? const [],
        EventBook.fromMap);
    _nextIds = Map<String, int>.from(change.nextIds);
    final recent = await _indexed!.readRecentGifts(80);
    _cachedGifts = recent.map(Gift.fromMap).toList(growable: false);
    _giftsCacheComplete = false;
    _revision = previous.revision + 1;
  }

  Future<T> _commitDelta<T>(
      Future<_IndexedChange<T>> Function(WebLedgerMetadata metadata)
          prepare) async {
    await _ensureInitialized();
    final result = Completer<T>();
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final committed = await withLedgerWriteLock(() async {
          var metadata = await _indexed!.readMetadata();
          if (metadata.revision != _revision) {
            await _reloadCachesFromIndexed(metadata);
            metadata = await _indexed!.readMetadata();
          }
          final change = await prepare(metadata);
          await _indexed!.applyChanges(
            expectedRevision: metadata.revision,
            upserts: change.upserts,
            deletes: change.deletes,
            nextIds: change.nextIds,
          );
          _revision = metadata.revision + 1;
          try {
            await _applySmallCacheDelta(change, metadata);
          } catch (_) {
            // 已提交的数据不因后续缓存刷新失败而向调用方报告写入失败。
            _revision = metadata.revision;
          }
          return change.value;
        });
        result.complete(committed);
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  Future<void> _ensureGiftWritable(Map<String, dynamic> giftRow) async {
    final bookId = giftRow['eventBookId'] as int?;
    if (bookId == null) return;
    final book = await _indexed!.readById('eventBooks', bookId);
    if (book == null) throw StateError('活动不存在');
    if (book['isClosed'] == 1 || book['isClosed'] == true) {
      throw StateError('活动已封账，请先重新开启');
    }
  }

  Future<void> _ensureGuestWritable(int guestId) async {
    await _checkRowsWritable(
        await _indexed!.readByIndex('gifts', 'byGuestId', guestId));
  }

  Future<void> _checkRowsWritable(List<Map<String, dynamic>> rows) async {
    for (final row in rows) {
      await _ensureGiftWritable(row);
    }
  }

  Future<void> _checkEntryGuardIndexed(EntryWriteGuard? guard) async {
    if (guard == null) return;
    for (final entry in guard.books.entries) {
      final bookRow = await _indexed!.readById('eventBooks', entry.key);
      final rows =
          await _indexed!.readByIndex('gifts', 'byEventBookId', entry.key);
      final book = bookRow == null ? null : EventBook.fromMap(bookRow);
      guard.checkBook(
          entry.key, book, rows.map(Gift.fromMap).toList(growable: false));
    }
    for (final entry in guard.records.entries) {
      final row = await _indexed!.readById('gifts', entry.key);
      guard.checkRecord(entry.key, row == null ? null : Gift.fromMap(row));
    }
  }

  Map<String, dynamic> _snapshot() => {
        'version': 3,
        'nextIds': Map<String, int>.from(_nextIds),
        'guests': _cachedGuests!.map((value) => value.toMap()).toList(),
        'eventBooks': _cachedEventBooks!.map((value) => value.toMap()).toList(),
        'gifts': _cachedGifts!.map((value) => value.toMap()).toList()
      };

  void _publish(Map<String, dynamic> snapshot) {
    _nextIds = Map<String, int>.from(snapshot['nextIds'] as Map);
    _cachedGuests =
        snapshotRows(snapshot, 'guests').map(Guest.fromMap).toList();
    _cachedEventBooks =
        snapshotRows(snapshot, 'eventBooks').map(EventBook.fromMap).toList();
    _cachedGifts = snapshotRows(snapshot, 'gifts').map(Gift.fromMap).toList()
      ..sort((a, b) {
        final dateOrder = b.date.compareTo(a.date);
        return dateOrder != 0 ? dateOrder : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    _giftsCacheComplete = true;
  }

  Future<T> _write<T>(T Function(Map<String, dynamic>) action,
      {bool allowBookState = false}) async {
    await _ensureInitialized();
    final result = Completer<T>();
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final completed = await withLedgerWriteLock(() async {
          final metadata = await _indexed!.readMetadata();
          if (metadata.revision != _revision) {
            await _reloadCachesFromIndexed(metadata);
          }
          await _ensureFullGiftCache();
          final before = _snapshot();
          final work = _snapshot();
          _nextIds = Map<String, int>.from(work['nextIds'] as Map);
          final value = action(work);
          work['nextIds'] = Map<String, int>.from(_nextIds);
          final next = normalizeSnapshot(work);
          if (!allowBookState) assertClosedHistoryUnchanged(before, next);
          final changes = _diffSnapshots(before, next);
          await _indexed!.applyChanges(
            expectedRevision: metadata.revision,
            upserts: changes.upserts,
            deletes: changes.deletes,
            nextIds: Map<String, int>.from(next['nextIds'] as Map),
          );
          _revision = metadata.revision + 1;
          _publish(next);
          return value;
        });
        result.complete(completed);
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  ({
    Map<String, List<Map<String, dynamic>>> upserts,
    Map<String, List<int>> deletes,
  }) _diffSnapshots(Map<String, dynamic> before, Map<String, dynamic> after) {
    final upserts = <String, List<Map<String, dynamic>>>{};
    final deletes = <String, List<int>>{};
    for (final collection in ledgerCollections) {
      final previous = {
        for (final row in snapshotRows(before, collection))
          row['id'] as int: row,
      };
      final current = snapshotRows(after, collection);
      final currentIds = <int>{};
      final changedRows = <Map<String, dynamic>>[];
      for (final row in current) {
        final id = row['id'] as int;
        currentIds.add(id);
        final old = previous[id];
        if (old == null || jsonEncode(old) != jsonEncode(row))
          changedRows.add(row);
      }
      final removedIds =
          previous.keys.where((id) => !currentIds.contains(id)).toList();
      if (changedRows.isNotEmpty) upserts[collection] = changedRows;
      if (removedIds.isNotEmpty) deletes[collection] = removedIds;
    }
    return (upserts: upserts, deletes: deletes);
  }
}
