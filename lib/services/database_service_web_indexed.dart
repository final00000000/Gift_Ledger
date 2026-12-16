import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/ledger/gift_list_page.dart';
import '../models/guest.dart';
import '../models/ledger/model_values.dart';
import 'ledger/ledger_snapshot.dart';
import 'ledger/entry_review.dart';
import 'ledger/web_write_lock_stub.dart'
    if (dart.library.js_interop) 'ledger/web_write_lock_browser.dart';
import 'ledger/web_indexed_storage.dart';
import 'statistics_computation_service.dart';
part 'ledger/web_statistics.part.dart';
part 'ledger/web_indexed_core.part.dart';

/// 为新写入的行分配持久身份，保证备份与跨设备合并可稳定识别记录。
Map<String, dynamic> _stableIndexedRow(Map<String, dynamic> row) => {
      ...row,
      'stableId': row['stableId'] ?? newStableId(),
    };

List<Map<String, dynamic>> _stableIndexedRows(
  dynamic rows,
  String collection,
) {
  if (rows is! List) throw FormatException('旧账本集合格式错误：$collection');
  return rows.map((value) {
    if (value is! Map) throw FormatException('旧账本记录格式错误：$collection');
    return _stableIndexedRow(Map<String, dynamic>.from(value));
  }).toList(growable: false);
}

/// 单键完整快照，串行提交成功后才发布内存状态。
class NativeDatabaseService with WebLedgerStatistics, WebIndexedLedgerCore {
  static final NativeDatabaseService _instance =
      NativeDatabaseService._internal();
  factory NativeDatabaseService() => _instance;
  NativeDatabaseService._internal() : _providedIndexedStorage = null;
  NativeDatabaseService.forTesting({WebIndexedLedgerStorage? indexedStorage})
      : _providedIndexedStorage = indexedStorage;
  static const snapshotKey = 'ledger_snapshot_v5';
  @override
  final WebIndexedLedgerStorage? _providedIndexedStorage;
  Future<int> insertGuest(Guest g) => _commitDelta((metadata) async {
        if (g.name.trim().isEmpty) throw const FormatException('联系人姓名不能为空');
        final id = metadata.nextIds['guests']!;
        final row = _stableIndexedRow({...g.toMap(), 'id': id});
        return _IndexedChange(
          value: id,
          upserts: {
            'guests': [row]
          },
          deletes: const {},
          nextIds: {...metadata.nextIds, 'guests': id + 1},
        );
      });

  Future<int> updateGuest(Guest g) => _commitDelta((metadata) async {
        if (g.name.trim().isEmpty) throw const FormatException('联系人姓名不能为空');
        final row = await _indexed!.readById('guests', g.id!);
        if (row == null)
          return _IndexedChange(
            value: 0,
            upserts: const {},
            deletes: const {},
            nextIds: metadata.nextIds,
          );
        assertStableIdentity(g.stableId, row['stableId']);
        await _ensureGuestWritable(g.id!);
        return _IndexedChange(
          value: 1,
          upserts: {
            'guests': [
              {...g.toMap(), 'stableId': row['stableId']}
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });
  Future<List<Guest>> getAllGuests() async {
    await _ensureSmallCachesCurrent();
    return List<Guest>.from(_cachedGuests!)
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  Future<Guest?> getGuestById(int id) async {
    await _ensureInitialized();
    final row = await _indexed!.readById('guests', id);
    return row == null ? null : Guest.fromMap(row);
  }

  Future<Guest?> getGuestByName(String name) async {
    final matches =
        (await getAllGuests()).where((g) => g.name == name).toList();
    if (matches.length > 1) throw StateError('存在同名联系人，请明确选择');
    return matches.firstOrNull;
  }

  Future<int> deleteGuest(int id) => _commitDelta((metadata) async {
        final guest = await _indexed!.readById('guests', id);
        if (guest == null) {
          return _IndexedChange(
              value: 0,
              upserts: const {},
              deletes: const {},
              nextIds: metadata.nextIds);
        }
        final related = await _indexed!.readByIndex('gifts', 'byGuestId', id);
        await _checkRowsWritable(related);
        final deletes = <int>{for (final row in related) row['id'] as int};
        final repaired = await _repairDeletedGiftLinks(related, deletes);
        return _IndexedChange(
          value: 1,
          upserts: repaired.isEmpty ? const {} : {'gifts': repaired},
          deletes: {
            'guests': [id],
            if (deletes.isNotEmpty) 'gifts': deletes.toList(),
          },
          nextIds: metadata.nextIds,
        );
      });
  Future<int> insertEventBook(EventBook b) => _commitDelta((metadata) async {
        if (b.name.trim().isEmpty) throw const FormatException('活动名称不能为空');
        final id = metadata.nextIds['eventBooks']!;
        return _IndexedChange(
          value: id,
          upserts: {
            'eventBooks': [
              _stableIndexedRow({...b.toMap(), 'id': id})
            ]
          },
          deletes: const {},
          nextIds: {...metadata.nextIds, 'eventBooks': id + 1},
        );
      });
  Future<int> updateEventBook(EventBook b) => _commitDelta((metadata) async {
        if (b.name.trim().isEmpty) throw const FormatException('活动名称不能为空');
        final old = await _indexed!.readById('eventBooks', b.id!);
        if (old == null) {
          return _IndexedChange(
            value: 0,
            upserts: const {},
            deletes: const {},
            nextIds: metadata.nextIds,
          );
        }
        assertStableIdentity(b.stableId, old['stableId']);
        if (old['isClosed'] == 1 || old['isClosed'] == true) {
          final changed = b.copyWith(
            isClosed: true,
            closedAt: old['closedAt'] == null
                ? null
                : DateTime.parse(old['closedAt'] as String),
          );
          if (changed.name != old['name'] ||
              changed.type != old['type'] ||
              changed.date.toIso8601String() != old['date'] ||
              changed.note != old['note'] ||
              changed.lunarDate != old['lunarDate']) {
            throw StateError('活动已封账');
          }
        }
        return _IndexedChange(
          value: 1,
          upserts: {
            'eventBooks': [
              {
                ...b.toMap(),
                'isClosed': old['isClosed'],
                'closedAt': old['closedAt'],
                'stableId': old['stableId']
              }
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });
  Future<List<EventBook>> getAllEventBooks() async {
    await _ensureSmallCachesCurrent();
    return List<EventBook>.from(_cachedEventBooks!)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<EventBook?> getEventBookById(int id) async =>
      (await getAllEventBooks()).where((b) => b.id == id).firstOrNull;
  Future<int> deleteEventBook(int id) => _commitDelta((metadata) async {
        final book = await _indexed!.readById('eventBooks', id);
        if (book == null) {
          return _IndexedChange(
              value: 0,
              upserts: const {},
              deletes: const {},
              nextIds: metadata.nextIds);
        }
        if (book['isClosed'] == 1 || book['isClosed'] == true) {
          throw StateError('活动已封账');
        }
        final related =
            await _indexed!.readByIndex('gifts', 'byEventBookId', id);
        await _checkRowsWritable(related);
        final allDeletes = <int>{for (final row in related) row['id'] as int};
        final repaired = await _repairDeletedGiftLinks(related, allDeletes);
        return _IndexedChange(
          value: 1,
          upserts: repaired.isEmpty ? const {} : {'gifts': repaired},
          deletes: {
            'eventBooks': [id],
            if (allDeletes.isNotEmpty) 'gifts': allDeletes.toList(),
          },
          nextIds: metadata.nextIds,
        );
      });

  /// 删除某些礼金前同时找正向与反向关系，避免留下单向断链。
  Future<List<Map<String, dynamic>>> _repairDeletedGiftLinks(
      List<Map<String, dynamic>> removedRows, Set<int> removedIds) async {
    final partners = <int, Map<String, dynamic>>{};
    for (final removed in removedRows) {
      final id = removed['id'] as int;
      final forwardId = removed['relatedRecordId'] as int?;
      if (forwardId != null && !removedIds.contains(forwardId)) {
        final row = await _indexed!.readById('gifts', forwardId);
        if (row != null) partners[forwardId] = row;
      }
      final reverseRows =
          await _indexed!.readByIndex('gifts', 'byRelatedRecordId', id);
      for (final row in reverseRows) {
        final partnerId = row['id'] as int;
        if (!removedIds.contains(partnerId)) partners[partnerId] = row;
      }
    }
    await _checkRowsWritable(partners.values.toList(growable: false));
    return [
      for (final row in partners.values)
        {...row, 'relatedRecordId': null, 'isReturned': 0}
    ];
  }

  Future<int> insertGift(Gift g) => _commitDelta((metadata) async {
        validateGift(g);
        final guest = await _indexed!.readById('guests', g.guestId);
        if (guest == null) throw StateError('联系人不存在');
        final id = metadata.nextIds['gifts']!;
        if (g.relatedRecordId != null) {
          throw StateError('请通过原子关联操作新增已关联记录');
        }
        final row = _stableIndexedRow(g.copyWith(id: id).toMap());
        await _ensureGiftWritable(row);
        return _IndexedChange(
          value: id,
          upserts: {
            'gifts': [row]
          },
          deletes: const {},
          nextIds: {...metadata.nextIds, 'gifts': id + 1},
        );
      });

  Future<void> insertGiftsBatch(List<Gift> gifts) async {
    if (gifts.isEmpty) return;
    await _commitDelta((metadata) async {
      var nextId = metadata.nextIds['gifts']!;
      final rows = <Map<String, dynamic>>[];
      final checkedGuestIds = <int>{};
      for (final gift in gifts) {
        validateGift(gift);
        if (gift.relatedRecordId != null) {
          throw StateError('批量新增不可直接写入关联，请使用原子记录录入');
        }
        if (checkedGuestIds.add(gift.guestId) &&
            await _indexed!.readById('guests', gift.guestId) == null) {
          throw StateError('联系人不存在');
        }
        final row = _stableIndexedRow(gift.copyWith(id: nextId).toMap());
        await _ensureGiftWritable(row);
        rows.add(row);
        nextId++;
      }
      return _IndexedChange(
        value: null,
        upserts: {'gifts': rows},
        deletes: const {},
        nextIds: {...metadata.nextIds, 'gifts': nextId},
      );
    });
  }

  @override
  Future<List<Gift>> getAllGifts() async {
    await _ensureInitialized();
    final gifts = (await _indexed!.readAll('gifts')).map(Gift.fromMap).toList()
      ..sort((a, b) {
        final dateOrder = b.date.compareTo(a.date);
        return dateOrder != 0 ? dateOrder : (b.id ?? 0).compareTo(a.id ?? 0);
      });
    return gifts;
  }

  Future<GiftListPage> getGiftPage(GiftListQuery query) async {
    await _ensureSmallCachesCurrent();
    final guestById = {for (final guest in _cachedGuests!) guest.id!: guest};
    final result = await _indexed!.readGiftPage(WebGiftPageQuery(
      offset: query.offset,
      limit: query.limit,
      isReceived: query.isReceived,
      eventType: query.category == 'all' ? null : query.category,
      guestNames: {
        for (final entry in guestById.entries) entry.key: entry.value.name
      },
      searchQuery: query.searchQuery,
      includeSummary: query.includeSummary,
    ));
    final page = result.rows.map(Gift.fromMap).toList(growable: false);
    return GiftListPage(
      query: query,
      gifts: page,
      guests: {
        for (final id in page.map((gift) => gift.guestId).toSet())
          if (guestById[id] case final guest?) id: guest,
      },
      totalCount: result.totalCount,
      totalAmount: result.totalAmount,
    );
  }

  @override
  Future<Gift?> getGiftById(int id) async {
    await _ensureInitialized();
    final row = await _indexed!.readById('gifts', id);
    return row == null ? null : Gift.fromMap(row);
  }

  Future<List<Gift>> getGiftsByGuest(int id) async {
    await _ensureInitialized();
    return (await _indexed!.readByIndex('gifts', 'byGuestId', id))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  @override
  Future<List<Gift>> getGiftsByEventBook(int id) async {
    await _ensureInitialized();
    return (await _indexed!.readByIndex('gifts', 'byEventBookId', id))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  Future<List<Gift>> getRecentGifts({int limit = 10}) async {
    await _ensureInitialized();
    return (await _indexed!.readRecentGifts(limit))
        .map(Gift.fromMap)
        .toList(growable: false);
  }

  /// 逐条读取 IndexedDB 礼金，统计期间只保留聚合结果，不构造全量模型。
  Future<void> scanGiftRows(
      void Function(Map<String, dynamic> row) visit) async {
    await _ensureInitialized();
    await _indexed!.scanGifts(visit);
  }

  /// Streams rows into the shared accumulator without materializing the ledger.
  Future<StatisticsOverview> getStatisticsOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) async {
    const computation = StatisticsComputationService();
    final accumulator = computation.createOverviewAccumulator(
      guests: const [],
      selectedYear: selectedYear,
      selectedCategory: selectedCategory,
      recentLimit: recentLimit,
    );
    await scanGiftRows(accumulator.addRow);
    final guests = await Future.wait(
      accumulator.requiredGuestIds.map(getGuestById),
    );
    accumulator.addGuests(guests.whereType<Guest>());
    return accumulator.build();
  }

  @override
  Future<int> updateReturnStatus(int giftId,
          {required bool isReturned, int? relatedRecordId}) =>
      _commitDelta((metadata) async {
        final row = await _indexed!.readById('gifts', giftId);
        if (row == null) throw StateError('礼金记录不存在');
        await _ensureGiftWritable(row);
        final previousId = row['relatedRecordId'] as int?;
        final updates = <Map<String, dynamic>>[];

        if (relatedRecordId != null) {
          if (!isReturned || relatedRecordId == giftId) {
            throw StateError('关联记录状态无效');
          }
          final partner = await _indexed!.readById('gifts', relatedRecordId);
          if (partner == null) throw StateError('关联记录不存在');
          await _ensureGiftWritable(partner);
          if (partner['guestId'] != row['guestId'] ||
              partner['isReceived'] == row['isReceived'] ||
              (partner['relatedRecordId'] != null &&
                  partner['relatedRecordId'] != giftId) ||
              (row['relatedRecordId'] != null &&
                  previousId != relatedRecordId)) {
            throw StateError('只能关联未被其他记录关联的同一联系人的收礼和送礼');
          }
          updates.add(
              {...row, 'relatedRecordId': relatedRecordId, 'isReturned': 1});
          updates.add({...partner, 'relatedRecordId': giftId, 'isReturned': 1});
        } else {
          updates.add({
            ...row,
            'relatedRecordId': null,
            'isReturned': isReturned ? 1 : 0
          });
          if (previousId != null) {
            final partner = await _indexed!.readById('gifts', previousId);
            if (partner != null && partner['relatedRecordId'] == giftId) {
              await _ensureGiftWritable(partner);
              updates
                  .add({...partner, 'relatedRecordId': null, 'isReturned': 0});
            }
          }
        }
        return _IndexedChange(
          value: 1,
          upserts: {'gifts': updates},
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });

  @override
  Future<int> incrementRemindedCount(int giftId) =>
      _commitDelta((metadata) async {
        final row = await _indexed!.readById('gifts', giftId);
        if (row == null)
          return _IndexedChange(
            value: 0,
            upserts: const {},
            deletes: const {},
            nextIds: metadata.nextIds,
          );
        await _ensureGiftWritable(row);
        return _IndexedChange(
          value: 1,
          upserts: {
            'gifts': [
              {
                ...row,
                'remindedCount':
                    ((row['remindedCount'] as num?)?.toInt() ?? 0) + 1
              }
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });

  @override
  Future<int> updateGift(Gift g) => _commitDelta((metadata) async {
        validateGift(g);
        final old = await _indexed!.readById('gifts', g.id!);
        if (old == null) {
          return _IndexedChange(
              value: 0,
              upserts: const {},
              deletes: const {},
              nextIds: metadata.nextIds);
        }
        assertStableIdentity(g.stableId, old['stableId']);
        await _ensureGiftWritable(old);
        final guest = await _indexed!.readById('guests', g.guestId);
        if (guest == null) throw StateError('联系人不存在');
        final related = old['relatedRecordId'] as int?;
        if (related != null &&
            (related != g.relatedRecordId ||
                old['guestId'] != g.guestId ||
                old['isReceived'] != (g.isReceived ? 1 : 0) ||
                old['isReturned'] != (g.isReturned ? 1 : 0))) {
          throw StateError('已关联记录不可单独修改联系人、方向或关联字段');
        }
        await _ensureGiftWritable(g.toMap());
        return _IndexedChange(
          value: 1,
          upserts: {
            'gifts': [
              {...g.toMap(), 'stableId': old['stableId']}
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });

  Future<int> deleteGift(int id) => _commitDelta((metadata) async {
        final row = await _indexed!.readById('gifts', id);
        if (row == null) {
          return _IndexedChange(
              value: 0,
              upserts: const {},
              deletes: const {},
              nextIds: metadata.nextIds);
        }
        await _ensureGiftWritable(row);
        final upserts = await _repairDeletedGiftLinks([row], {id});
        return _IndexedChange(
          value: 1,
          upserts: upserts.isEmpty ? const {} : {'gifts': upserts},
          deletes: {
            'gifts': [id]
          },
          nextIds: metadata.nextIds,
        );
      });

  @override
  Future<void> linkGiftRecordsAtomic(int first, int second) =>
      _commitDelta((metadata) async {
        if (first == second) throw StateError('关联记录不存在');
        final a = await _indexed!.readById('gifts', first);
        final b = await _indexed!.readById('gifts', second);
        if (a == null || b == null) throw StateError('关联记录不存在');
        await _ensureGiftWritable(a);
        await _ensureGiftWritable(b);
        if (a['guestId'] != b['guestId'] ||
            a['isReceived'] == b['isReceived']) {
          throw StateError('只能关联同一联系人的收礼和送礼');
        }
        if ([a, b].any((row) =>
            row['relatedRecordId'] != null &&
            row['relatedRecordId'] != first &&
            row['relatedRecordId'] != second)) {
          throw StateError('记录已经关联其他往来');
        }
        return _IndexedChange(
          value: null,
          upserts: {
            'gifts': [
              {...a, 'relatedRecordId': second, 'isReturned': 1},
              {...b, 'relatedRecordId': first, 'isReturned': 1},
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });
  Future<void> saveGiftWithGuest(Gift gift, Guest guest) async {
    await insertGiftEntries([gift], [guest]);
  }

  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
          {EntryWriteGuard? guard}) =>
      _commitDelta((metadata) async {
        await _checkEntryGuardIndexed(guard);
        if (gifts.length != guests.length) throw ArgumentError('联系人和记录数量不一致');
        final insertedIds = <String, int>{};
        final existingGuestRows = <int, Map<String, dynamic>>{};
        final seenGuestIdentities = <int, String?>{};
        final guestRows = <Map<String, dynamic>>[];
        final giftRows = <Map<String, dynamic>>[];
        final linkedSourceIds = <int>{};
        var nextGuestId = metadata.nextIds['guests']!;
        var nextGiftId = metadata.nextIds['gifts']!;
        for (final guest in guests.where((g) => g.id != null)) {
          final row = existingGuestRows[guest.id!] ??=
              (await _indexed!.readById('guests', guest.id!)) ?? {};
          if (row.isEmpty) throw StateError('所选联系人已不存在');
          final previousIdentity = seenGuestIdentities[guest.id!];
          if (previousIdentity != null && guest.stableId != null) {
            assertStableIdentity(guest.stableId, previousIdentity);
          }
          seenGuestIdentities[guest.id!] =
              guest.stableId ?? previousIdentity ?? row['stableId'] as String?;
          assertStableIdentity(guest.stableId, row['stableId']);
        }
        for (var i = 0; i < gifts.length; i++) {
          validateGift(gifts[i]);
          if (guests[i].id == null && guests[i].name.trim().isEmpty) {
            throw const FormatException('联系人姓名不能为空');
          }
          final stable = guests[i].stableId;
          final id = guests[i].id ??
              (stable == null ? null : insertedIds[stable]) ??
              nextGuestId++;
          if (guests[i].id == null &&
              (stable == null || insertedIds[stable] == null)) {
            guestRows.add(_stableIndexedRow({...guests[i].toMap(), 'id': id}));
          }
          if (stable != null) insertedIds[stable] = id;
          final inserted = nextGiftId++;
          final giftRow = _stableIndexedRow(
              gifts[i].copyWith(id: inserted, guestId: id).toMap());
          await _ensureGiftWritable(giftRow);
          giftRows.add(giftRow);
          final related = gifts[i].relatedRecordId;
          if (related != null) {
            if (!linkedSourceIds.add(related)) {
              throw StateError('同一批记录不能重复关联同一条原记录');
            }
            final source = await _indexed!.readById('gifts', related);
            if (source == null) throw StateError('关联记录不存在');
            await _ensureGiftWritable(source);
            if (source['guestId'] != id ||
                source['isReceived'] == (gifts[i].isReceived ? 1 : 0) ||
                source['isReturned'] == 1 ||
                source['relatedRecordId'] != null) {
              throw StateError('关联记录身份、方向或状态已变化');
            }
            final reverseLinks = await _indexed!
                .readByIndex('gifts', 'byRelatedRecordId', related);
            if (reverseLinks.isNotEmpty) {
              throw StateError('关联记录已经被其他记录引用');
            }
            giftRows.add({
              ...source,
              'relatedRecordId': inserted,
              'isReturned': 1,
            });
            giftRows[giftRows.length - 2] = {
              ...giftRow,
              'isReturned': 1,
              'relatedRecordId': related,
            };
          }
        }
        return _IndexedChange(
          value: gifts.length,
          upserts: {
            if (guestRows.isNotEmpty) 'guests': guestRows,
            if (giftRows.isNotEmpty) 'gifts': giftRows,
          },
          deletes: const {},
          nextIds: {
            ...metadata.nextIds,
            'guests': nextGuestId,
            'gifts': nextGiftId,
          },
        );
      });
  Future<void> mergeContacts(int sourceId, int targetId,
          {Guest? mergedContact,
          String? expectedSourceStableId,
          String? expectedTargetStableId}) =>
      _commitDelta((metadata) async {
        if (sourceId == targetId) throw ArgumentError('不能合并同一个联系人');
        final sourceRow = await _indexed!.readById('guests', sourceId);
        final targetRow = await _indexed!.readById('guests', targetId);
        if (sourceRow == null || targetRow == null) {
          throw StateError('联系人不存在');
        }
        final source = Guest.fromMap(sourceRow);
        final target = Guest.fromMap(targetRow);
        assertStableIdentity(expectedSourceStableId, source.stableId);
        assertStableIdentity(expectedTargetStableId, target.stableId);
        assertStableIdentity(mergedContact?.stableId, target.stableId);
        await _ensureGuestWritable(sourceId);
        await _ensureGuestWritable(targetId);
        final merged = (mergedContact ??
                target.copyWith(
                    aliases: {
                  ...target.aliases,
                  ...source.aliases,
                  source.name,
                }.where((n) => n != target.name).toList()))
            .copyWith(id: target.id, stableId: target.stableId);
        final sourceGifts =
            await _indexed!.readByIndex('gifts', 'byGuestId', sourceId);
        return _IndexedChange(
          value: null,
          upserts: {
            'guests': [merged.toMap()],
            if (sourceGifts.isNotEmpty)
              'gifts': [
                for (final row in sourceGifts) {...row, 'guestId': targetId}
              ],
          },
          deletes: {
            'guests': [sourceId]
          },
          nextIds: metadata.nextIds,
        );
      });
  Future<void> setBookClosed(int id, bool closed,
          {String? expectedBookDigest}) =>
      _commitDelta((metadata) async {
        final row = await _indexed!.readById('eventBooks', id);
        if (row == null) throw StateError('活动不存在');
        final giftRows =
            await _indexed!.readByIndex('gifts', 'byEventBookId', id);
        if (expectedBookDigest != null &&
            bookReviewDigest(
                  EventBook.fromMap(row),
                  giftRows.map(Gift.fromMap).toList(growable: false),
                ) !=
                expectedBookDigest) {
          throw StateError('活动记录已变化，请重新核对');
        }
        return _IndexedChange(
          value: null,
          upserts: {
            'eventBooks': [
              {
                ...row,
                'isClosed': closed ? 1 : 0,
                'closedAt': closed ? DateTime.now().toIso8601String() : null,
              }
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });

  Future<void> saveGiftPayment(int id, String method) =>
      _commitDelta((metadata) async {
        if (!PaymentMethods.isValid(method)) {
          throw const FormatException('收款方式无效');
        }
        final row = await _indexed!.readById('gifts', id);
        if (row == null) throw StateError('记录不存在');
        await _ensureGiftWritable(row);
        return _IndexedChange(
          value: null,
          upserts: {
            'gifts': [
              {...row, 'paymentMethod': method}
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });
  Future<void> saveGiftAttachments(int id, List<String> ids,
          {List<String>? expectedIds}) =>
      _commitDelta((metadata) async {
        final row = await _indexed!.readById('gifts', id);
        if (row == null) throw StateError('记录不存在');
        await _ensureGiftWritable(row);
        if (expectedIds != null &&
            jsonEncode(decodeStringList(row['attachmentIds'])) !=
                jsonEncode(expectedIds)) {
          throw StateError('凭证已更新，请重新打开');
        }
        validateGift(Gift.fromMap({...row, 'attachmentIds': jsonEncode(ids)}));
        return _IndexedChange(
          value: null,
          upserts: {
            'gifts': [
              {...row, 'attachmentIds': jsonEncode(ids)}
            ],
          },
          deletes: const {},
          nextIds: metadata.nextIds,
        );
      });
  Future<void> updateGiftWithGuest(Gift gift, Guest? guest,
          {EntryWriteGuard? guard}) =>
      _commitDelta((metadata) async {
        await _checkEntryGuardIndexed(guard);
        final oldGift = await _indexed!.readById('gifts', gift.id!);
        if (oldGift == null) throw StateError('记录不存在');
        assertStableIdentity(gift.stableId, oldGift['stableId']);
        await _ensureGiftWritable(oldGift);
        final oldRelatedId = oldGift['relatedRecordId'];
        if (oldRelatedId != null &&
            (oldRelatedId != gift.relatedRecordId ||
                oldGift['guestId'] != gift.guestId ||
                oldGift['isReceived'] != (gift.isReceived ? 1 : 0) ||
                oldGift['isReturned'] != (gift.isReturned ? 1 : 0))) {
          throw StateError('已关联记录不可单独修改联系人、方向或关联字段');
        }
        var savedGift = gift;
        var nextGuestId = metadata.nextIds['guests']!;
        final guestRows = <Map<String, dynamic>>[];
        if (guest != null && guest.id == null) {
          if (guest.name.trim().isEmpty) {
            throw const FormatException('联系人姓名不能为空');
          }
          savedGift = gift.copyWith(guestId: nextGuestId);
          guestRows
              .add(_stableIndexedRow({...guest.toMap(), 'id': nextGuestId}));
          nextGuestId++;
        } else if (guest != null) {
          if (guest.id != gift.guestId) throw ArgumentError('联系人身份不一致');
          final current = await _indexed!.readById('guests', guest.id!);
          if (current == null) throw StateError('联系人不存在');
          assertStableIdentity(guest.stableId, current['stableId']);
          await _ensureGuestWritable(guest.id!);
          guestRows.add({...guest.toMap(), 'stableId': current['stableId']});
        } else {
          if (gift.guestId != oldGift['guestId']) {
            throw ArgumentError('联系人身份不一致');
          }
          if (await _indexed!.readById('guests', gift.guestId) == null) {
            throw StateError('联系人不存在');
          }
        }
        validateGift(savedGift);
        await _ensureGiftWritable(savedGift.toMap());
        return _IndexedChange(
          value: null,
          upserts: {
            if (guestRows.isNotEmpty) 'guests': guestRows,
            'gifts': [
              {...savedGift.toMap(), 'stableId': oldGift['stableId']}
            ],
          },
          deletes: const {},
          nextIds: {...metadata.nextIds, 'guests': nextGuestId},
        );
      });
  Future<Map<String, dynamic>> exportSnapshot() async {
    await _ensureInitialized();
    await _pendingWrite;
    return withLedgerWriteLock(() async {
      final metadata = await _indexed!.readMetadata();
      final results = await Future.wait<List<Map<String, dynamic>>>([
        _indexed!.readAll('guests'),
        _indexed!.readAll('eventBooks'),
        _indexed!.readAll('gifts'),
      ]);
      return normalizeSnapshot({
        'version': 3,
        'nextIds': metadata.nextIds,
        'guests': results[0],
        'eventBooks': results[1],
        'gifts': results[2],
      });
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

class _IndexedChange<T> {
  const _IndexedChange({
    required this.value,
    required this.upserts,
    required this.deletes,
    required this.nextIds,
  });

  final T value;
  final Map<String, List<Map<String, dynamic>>> upserts;
  final Map<String, List<int>> deletes;
  final Map<String, int> nextIds;
}
