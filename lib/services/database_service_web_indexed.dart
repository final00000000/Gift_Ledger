import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/model_values.dart';
import 'ledger/ledger_snapshot.dart';
import 'ledger/entry_review.dart';
import 'ledger/web_write_lock_stub.dart'
    if (dart.library.js_interop) 'ledger/web_write_lock_browser.dart';
part 'ledger/web_statistics.part.dart';

/// 单键完整快照，串行提交成功后才发布内存状态。
class NativeDatabaseService with WebLedgerStatistics {
  static final NativeDatabaseService _instance =
      NativeDatabaseService._internal();
  factory NativeDatabaseService() => _instance;
  NativeDatabaseService._internal();
  NativeDatabaseService.forTesting();
  static const snapshotKey = 'ledger_snapshot_v5';
  SharedPreferences? _prefs;
  Future<void>? _initializing;
  Future<void> _pendingWrite = Future.value();
  Map<String, int> _nextIds = {};
  List<Guest>? _cachedGuests;
  @override
  List<Gift>? _cachedGifts;
  List<EventBook>? _cachedEventBooks;
  @override
  Future<void> _ensureInitialized() =>
      _initializing ??= withLedgerWriteLock(_load);
  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    await _prefs!.reload();
    final saved = _prefs!.getString(snapshotKey);
    if (saved != null) {
      _publish(normalizeSnapshot(
          Map<String, dynamic>.from(jsonDecode(saved) as Map)));
      return;
    }
    List<Map<String, dynamic>> legacy(String key) {
      final text = _prefs!.getString(key);
      final list = text == null ? <dynamic>[] : jsonDecode(text) as List;
      return list
          .map((v) => Map<String, dynamic>.from(v as Map))
          .map((v) => {...v, 'stableId': v['stableId'] ?? newStableId()})
          .toList();
    }

    final oldGifts = legacy('gifts');
    final validIds = oldGifts.map((g) => g['id']).toSet();
    var repaired = 0;
    final repairedGifts = oldGifts.map((g) {
      if (g['relatedRecordId'] != null &&
          (!validIds.contains(g['relatedRecordId']) ||
              g['relatedRecordId'] == g['id'])) {
        repaired++;
        return {...g, 'relatedRecordId': null};
      }
      return g;
    }).toList();
    if (repaired > 0)
      await _prefs!.setInt('ledger_v5_repaired_links', repaired);
    final migrated = normalizeSnapshot({
      'guests': legacy('guests'),
      'eventBooks': legacy('event_books'),
      'gifts': repairedGifts,
      'nextIds': {
        'guests': _prefs!.getInt('next_guest_id') ?? 1,
        'eventBooks': _prefs!.getInt('next_event_book_id') ?? 1,
        'gifts': _prefs!.getInt('next_gift_id') ?? 1,
      }
    });
    if (!await _prefs!.setString(snapshotKey, jsonEncode(migrated))) {
      throw StateError('账本迁移失败，原数据未更改');
    }
    _publish(migrated);
  }

  Map<String, dynamic> _snapshot() => {
        'version': 3,
        'nextIds': Map<String, int>.from(_nextIds),
        'guests': _cachedGuests!.map((v) => v.toMap()).toList(),
        'eventBooks': _cachedEventBooks!.map((v) => v.toMap()).toList(),
        'gifts': _cachedGifts!.map((v) => v.toMap()).toList()
      };
  void _publish(Map<String, dynamic> s) {
    _nextIds = Map<String, int>.from(s['nextIds'] as Map);
    _cachedGuests = snapshotRows(s, 'guests').map(Guest.fromMap).toList();
    _cachedEventBooks =
        snapshotRows(s, 'eventBooks').map(EventBook.fromMap).toList();
    _cachedGifts = snapshotRows(s, 'gifts').map(Gift.fromMap).toList();
  }

  @override
  Future<T> _write<T>(T Function(Map<String, dynamic>) action,
      {bool allowBookState = false}) async {
    await _ensureInitialized();
    final result = Completer<T>();
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final completed = await withLedgerWriteLock(() async {
          await _prefs!.reload();
          final saved = _prefs!.getString(snapshotKey);
          if (saved != null)
            _publish(normalizeSnapshot(
                Map<String, dynamic>.from(jsonDecode(saved) as Map)));
          final before = _snapshot();
          final work = _snapshot();
          _nextIds = Map<String, int>.from(work['nextIds'] as Map);
          final value = action(work);
          work['nextIds'] = Map<String, int>.from(_nextIds);
          final next = normalizeSnapshot(work);
          if (!allowBookState) assertClosedHistoryUnchanged(before, next);
          if (!await _prefs!.setString(snapshotKey, jsonEncode(next))) {
            throw StateError('保存失败，账本未更改');
          }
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

  int _insert(Map<String, dynamic> s, String key, Map<String, dynamic> value) {
    final rows = s[key] as List<Map<String, dynamic>>;
    final id = _nextIds[key]!;
    _nextIds[key] = id + 1;
    rows.add(
        {...value, 'id': id, 'stableId': value['stableId'] ?? newStableId()});
    s[key] = rows;
    return id;
  }

  int _update(Map<String, dynamic> s, String key, Map<String, dynamic> value) {
    final rows = snapshotRows(s, key);
    final i = rows.indexWhere((r) => r['id'] == value['id']);
    if (i < 0) return 0;
    assertStableIdentity(value['stableId'] as String?, rows[i]['stableId']);
    rows[i] = {...value, 'stableId': rows[i]['stableId']};
    s[key] = rows;
    return 1;
  }

  void _removeGifts(Map<String, dynamic> s, Set<dynamic> ids) {
    s['gifts'] = snapshotRows(s, 'gifts')
        .where((r) => !ids.contains(r['id']))
        .map((r) => ids.contains(r['relatedRecordId'])
            ? {...r, 'relatedRecordId': null, 'isReturned': 0}
            : r)
        .toList();
  }

  Future<int> insertGuest(Guest g) =>
      _write((s) => _insert(s, 'guests', g.toMap()));
  Future<int> updateGuest(Guest g) =>
      _write((s) => _update(s, 'guests', g.toMap()));
  Future<List<Guest>> getAllGuests() async {
    await _ensureInitialized();
    return List<Guest>.from(_cachedGuests!)
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<Guest?> getGuestById(int id) async =>
      (await getAllGuests()).where((g) => g.id == id).firstOrNull;
  Future<Guest?> getGuestByName(String name) async {
    final matches =
        (await getAllGuests()).where((g) => g.name == name).toList();
    if (matches.length > 1) throw StateError('存在同名联系人，请明确选择');
    return matches.firstOrNull;
  }

  Future<int> deleteGuest(int id) => _write((s) {
        _removeGifts(
            s,
            snapshotRows(s, 'gifts')
                .where((r) => r['guestId'] == id)
                .map((r) => r['id'])
                .toSet());
        final rows = snapshotRows(s, 'guests');
        s['guests'] = rows.where((r) => r['id'] != id).toList();
        return rows.where((r) => r['id'] == id).length;
      });
  Future<int> insertEventBook(EventBook b) =>
      _write((s) => _insert(s, 'eventBooks', b.toMap()));
  Future<int> updateEventBook(EventBook b) => _write((s) {
        final old = snapshotRows(s, 'eventBooks')
            .where((r) => r['id'] == b.id)
            .firstOrNull;
        if (old == null) return 0;
        return _update(s, 'eventBooks', {
          ...b.toMap(),
          'isClosed': old['isClosed'],
          'closedAt': old['closedAt']
        });
      });
  Future<List<EventBook>> getAllEventBooks() async {
    await _ensureInitialized();
    return List<EventBook>.from(_cachedEventBooks!)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<EventBook?> getEventBookById(int id) async =>
      (await getAllEventBooks()).where((b) => b.id == id).firstOrNull;
  Future<int> deleteEventBook(int id) => _write((s) {
        _removeGifts(
            s,
            snapshotRows(s, 'gifts')
                .where((r) => r['eventBookId'] == id)
                .map((r) => r['id'])
                .toSet());
        final rows = snapshotRows(s, 'eventBooks');
        s['eventBooks'] = rows.where((r) => r['id'] != id).toList();
        return rows.where((r) => r['id'] == id).length;
      });
  Future<int> insertGift(Gift g) =>
      _write((s) => _insert(s, 'gifts', g.toMap()));
  Future<void> insertGiftsBatch(List<Gift> gifts) => _write((s) {
        for (final g in gifts) {
          _insert(s, 'gifts', g.toMap());
        }
      });
  @override
  Future<List<Gift>> getAllGifts() async {
    await _ensureInitialized();
    return List<Gift>.from(_cachedGifts!)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<Gift?> getGiftById(int id) async =>
      (await getAllGifts()).where((g) => g.id == id).firstOrNull;
  Future<List<Gift>> getGiftsByGuest(int id) async =>
      (await getAllGifts()).where((g) => g.guestId == id).toList();
  @override
  Future<List<Gift>> getGiftsByEventBook(int id) async =>
      (await getAllGifts()).where((g) => g.eventBookId == id).toList();
  Future<List<Gift>> getRecentGifts({int limit = 10}) async {
    final list = await getAllGifts();
    list.sort((a, b) => b.id!.compareTo(a.id!));
    return list.take(limit).toList();
  }

  @override
  Future<int> updateGift(Gift g) =>
      _write((s) => _update(s, 'gifts', g.toMap()));
  Future<int> deleteGift(int id) => _write((s) {
        final count =
            snapshotRows(s, 'gifts').where((r) => r['id'] == id).length;
        _removeGifts(s, {id});
        return count;
      });
  Future<void> saveGiftWithGuest(Gift gift, Guest guest) async {
    await insertGiftEntries([gift], [guest]);
  }

  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
          {EntryWriteGuard? guard}) =>
      _write((s) {
        _checkEntryGuard(s, guard);
        if (gifts.length != guests.length) throw ArgumentError('联系人和记录数量不一致');
        final insertedIds = <String, int>{};
        final existing = {
          for (final row in snapshotRows(s, 'guests')) row['id']: row
        };
        for (final guest in guests.where((g) => g.id != null)) {
          final row = existing[guest.id];
          if (row == null) throw StateError('所选联系人已不存在');
          assertStableIdentity(guest.stableId, row['stableId']);
        }
        for (var i = 0; i < gifts.length; i++) {
          final stable = guests[i].stableId;
          final id = guests[i].id ??
              (stable == null ? null : insertedIds[stable]) ??
              _insert(s, 'guests', guests[i].toMap());
          if (stable != null) insertedIds[stable] = id;
          final inserted = _insert(
              s, 'gifts', gifts[i].copyWith(id: null, guestId: id).toMap());
          final related = gifts[i].relatedRecordId;
          if (related != null) {
            final rows = snapshotRows(s, 'gifts');
            final source = rows.firstWhere((r) => r['id'] == related);
            if (source['guestId'] != id ||
                source['isReceived'] == (gifts[i].isReceived ? 1 : 0) ||
                source['isReturned'] == 1 ||
                source['relatedRecordId'] != null) {
              throw StateError('关联记录身份、方向或状态已变化');
            }
            _update(s, 'gifts',
                {...source, 'relatedRecordId': inserted, 'isReturned': 1});
            final current =
                snapshotRows(s, 'gifts').firstWhere((r) => r['id'] == inserted);
            _update(s, 'gifts', {...current, 'isReturned': 1});
          }
        }
        return gifts.length;
      });
  Future<void> mergeContacts(int sourceId, int targetId,
          {Guest? mergedContact,
          String? expectedSourceStableId,
          String? expectedTargetStableId}) =>
      _write((s) {
        if (sourceId == targetId) throw ArgumentError('不能合并同一个联系人');
        final rows = snapshotRows(s, 'guests');
        final source =
            Guest.fromMap(rows.firstWhere((r) => r['id'] == sourceId));
        final target =
            Guest.fromMap(rows.firstWhere((r) => r['id'] == targetId));
        assertStableIdentity(expectedSourceStableId, source.stableId);
        assertStableIdentity(expectedTargetStableId, target.stableId);
        assertStableIdentity(mergedContact?.stableId, target.stableId);
        final merged = (mergedContact ??
                target.copyWith(
                    aliases: {
                  ...target.aliases,
                  ...source.aliases,
                  source.name,
                }.where((n) => n != target.name).toList()))
            .copyWith(id: target.id, stableId: target.stableId);
        _update(s, 'guests', merged.toMap());
        s['guests'] = snapshotRows(s, 'guests')
            .where((r) => r['id'] != sourceId)
            .toList();
        s['gifts'] = snapshotRows(s, 'gifts')
            .map((r) =>
                r['guestId'] == sourceId ? {...r, 'guestId': targetId} : r)
            .toList();
      });
  Future<void> setBookClosed(int id, bool closed,
          {String? expectedBookDigest}) =>
      _write((s) {
        final rows = snapshotRows(s, 'eventBooks');
        final index = rows.indexWhere((r) => r['id'] == id);
        if (index < 0) throw StateError('活动不存在');
        if (expectedBookDigest != null &&
            bookReviewDigest(
                    EventBook.fromMap(rows[index]),
                    snapshotRows(s, 'gifts')
                        .where((g) => g['eventBookId'] == id)
                        .map(Gift.fromMap)
                        .toList()) !=
                expectedBookDigest) {
          throw StateError('活动记录已变化，请重新核对');
        }
        rows[index] = {
          ...rows[index],
          'isClosed': closed ? 1 : 0,
          'closedAt': closed ? DateTime.now().toIso8601String() : null
        };
        s['eventBooks'] = rows;
      }, allowBookState: true);
  Future<void> saveGiftPayment(int id, String method) => _write((s) {
        final row = snapshotRows(s, 'gifts').firstWhere((r) => r['id'] == id);
        _update(s, 'gifts', {...row, 'paymentMethod': method});
      });
  Future<void> saveGiftAttachments(int id, List<String> ids,
          {List<String>? expectedIds}) =>
      _write((s) {
        final row = snapshotRows(s, 'gifts').firstWhere((r) => r['id'] == id);
        if (expectedIds != null &&
            jsonEncode(decodeStringList(row['attachmentIds'])) !=
                jsonEncode(expectedIds)) {
          throw StateError('凭证已更新，请重新打开');
        }
        _update(s, 'gifts', {...row, 'attachmentIds': jsonEncode(ids)});
      });
  Future<void> updateGiftWithGuest(Gift gift, Guest? guest,
          {EntryWriteGuard? guard}) =>
      _write((s) {
        _checkEntryGuard(s, guard);
        var savedGift = gift;
        if (guest != null && guest.id == null) {
          savedGift =
              gift.copyWith(guestId: _insert(s, 'guests', guest.toMap()));
        } else if (guest != null) {
          if (guest.id != gift.guestId) throw ArgumentError('联系人身份不一致');
          if (_update(s, 'guests', guest.toMap()) != 1)
            throw StateError('联系人不存在');
        }
        if (_update(s, 'gifts', savedGift.toMap()) != 1)
          throw StateError('记录不存在');
      });
  void _checkEntryGuard(Map<String, dynamic> snapshot, EntryWriteGuard? guard) {
    if (guard == null) return;
    final books = {
      for (final row in snapshotRows(snapshot, 'eventBooks'))
        row['id'] as int: EventBook.fromMap(row)
    };
    final gifts = snapshotRows(snapshot, 'gifts').map(Gift.fromMap).toList();
    for (final id in guard.books.keys) {
      guard.checkBook(
          id, books[id], gifts.where((g) => g.eventBookId == id).toList());
    }
    final byId = {for (final gift in gifts) gift.id: gift};
    for (final id in guard.records.keys) {
      guard.checkRecord(id, byId[id]);
    }
  }

  Future<Map<String, dynamic>> exportSnapshot() async {
    await _ensureInitialized();
    await _pendingWrite;
    return withLedgerWriteLock(() async {
      await _prefs!.reload();
      final saved = _prefs!.getString(snapshotKey);
      if (saved != null)
        _publish(normalizeSnapshot(
            Map<String, dynamic>.from(jsonDecode(saved) as Map)));
      return _snapshot();
    });
  }

  Future<void> applyMergedSnapshot(String digest, Map<String, dynamic> next) =>
      _write((s) {
        if (snapshotDigest(s) != digest) throw StateError('账本已变化，请重新预检');
        final normalized = normalizeSnapshot(next);
        final importedCounters =
            Map<String, int>.from(normalized['nextIds'] as Map);
        for (final key in ledgerCollections) {
          if (importedCounters[key]! > _nextIds[key]!)
            _nextIds[key] = importedCounters[key]!;
        }
        for (final key in ledgerCollections) {
          s[key] = normalized[key];
        }
      });
  Future<void> restoreSnapshot(Map<String, dynamic> next) => _write((s) {
        final normalized = normalizeSnapshot(next);
        final importedCounters =
            Map<String, int>.from(normalized['nextIds'] as Map);
        for (final key in ledgerCollections) {
          if (importedCounters[key]! > _nextIds[key]!)
            _nextIds[key] = importedCounters[key]!;
        }
        for (final key in ledgerCollections) {
          s[key] = normalized[key];
        }
      });
}

final nativeDb = NativeDatabaseService();
