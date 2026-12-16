import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/ledger/gift_list_page.dart';
import '../models/guest.dart';
import '../models/ledger/statistics_overview.dart';
import 'ledger/native_ledger.dart';
import 'ledger/ledger_snapshot.dart';
import 'ledger/entry_review.dart';
import 'ledger/native_statistics_queries.dart';

/// 原生平台的数据库服务
class NativeDatabaseService {
  static final NativeDatabaseService _instance =
      NativeDatabaseService._internal();
  static Database? _database;

  factory NativeDatabaseService() => _instance;

  NativeDatabaseService._internal() : _providedDatabase = null;
  NativeDatabaseService.forTesting(Database database)
      : _providedDatabase = database;
  final Database? _providedDatabase;

  Future<Database> get database async {
    if (_providedDatabase != null) return _providedDatabase;
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = '$dbPath/gift_money.db';

    return await openDatabase(
      path,
      version: 9,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE guests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        relationship TEXT NOT NULL,
        phone TEXT,
        note TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE event_books (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        lunarDate TEXT,
        note TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE gifts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        guestId INTEGER NOT NULL,
        amount REAL NOT NULL,
        isReceived INTEGER NOT NULL,
        eventType TEXT NOT NULL,
        eventBookId INTEGER,
        date TEXT NOT NULL,
        note TEXT,
        relatedRecordId INTEGER,
        isReturned INTEGER NOT NULL DEFAULT 0,
        returnDueDate TEXT,
        remindedCount INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (guestId) REFERENCES guests (id),
        FOREIGN KEY (eventBookId) REFERENCES event_books (id)
      )
    ''');
    // 创建索引以优化查询性能
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_eventBookId ON gifts(eventBookId)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_date_stats ON gifts(date DESC, id DESC, isReceived, amount, eventType)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_amount_stats ON gifts(amount, date DESC, id DESC)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_guest_stats ON gifts(guestId, date DESC, id DESC)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_isReceived ON gifts(isReceived)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_isReturned ON gifts(isReturned)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_gifts_composite ON gifts(isReceived, date DESC)');
    await db
        .execute('CREATE INDEX IF NOT EXISTS idx_guests_name ON guests(name)');
    await upgradeLedgerV5(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // 添加还礼追踪字段
      await db.execute('ALTER TABLE gifts ADD COLUMN relatedRecordId INTEGER');
      await db.execute(
          'ALTER TABLE gifts ADD COLUMN isReturned INTEGER NOT NULL DEFAULT 0');
      await db.execute('ALTER TABLE gifts ADD COLUMN returnDueDate TEXT');
      await db.execute(
          'ALTER TABLE gifts ADD COLUMN remindedCount INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE event_books (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          date TEXT NOT NULL,
          lunarDate TEXT,
          note TEXT,
          createdAt TEXT NOT NULL
        )
      ''');
      await db.execute('ALTER TABLE gifts ADD COLUMN eventBookId INTEGER');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_eventBookId ON gifts(eventBookId)');
    }
    if (oldVersion < 4) {
      // v4: 添加性能优化索引
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_guestId ON gifts(guestId)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_date ON gifts(date DESC)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_isReceived ON gifts(isReceived)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_isReturned ON gifts(isReturned)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_composite ON gifts(isReceived, date DESC)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_guests_name ON guests(name)');
    }
    if (oldVersion < 5) await upgradeLedgerV5(db);
    if (oldVersion < 7) {
      // 同时覆盖日期顺序分页与年度汇总，避免排序和逐行回表。
      await db.execute('DROP INDEX IF EXISTS idx_gifts_date_stats');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_date_stats ON gifts(date DESC, id DESC, isReceived, amount)');
    }
    if (oldVersion < 8) {
      // 覆盖洞察分组字段，减少百万条记录下的临时排序和回表。
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_amount_stats ON gifts(amount, date DESC, id DESC)');
      await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_gifts_guest_stats ON gifts(guestId, date DESC, id DESC)');
    }
    if (oldVersion < 9) {
      // 日期、收支、金额和分类同时覆盖统计页的年度扫描。
      await db.execute('DROP INDEX IF EXISTS idx_gifts_date_stats');
      await db.execute(
          'CREATE INDEX idx_gifts_date_stats ON gifts(date DESC, id DESC, isReceived, amount, eventType)');
      // 新复合索引均以日期或联系人开头，替代这两个重复前缀索引。
      await db.execute('DROP INDEX IF EXISTS idx_gifts_date');
      await db.execute('DROP INDEX IF EXISTS idx_gifts_guestId');
    }
  }

  // 原子快照提交与领域操作，由共享服务使用。
  Future<Map<String, dynamic>> exportSnapshot() async {
    final db = await database;
    return db.transaction(readLedgerSnapshot);
  }

  Future<void> applyMergedSnapshot(
      String digest, Map<String, dynamic> snapshot) async {
    final db = await database;
    await db.transaction(
        (tx) => commitLedgerSnapshot(tx, snapshot, expectedDigest: digest));
  }

  Future<void> restoreSnapshot(Map<String, dynamic> snapshot) async {
    final db = await database;
    await db.transaction((tx) => commitLedgerSnapshot(tx, snapshot));
  }

  Future<void> mergeContacts(int sourceId, int targetId,
      {Guest? mergedContact,
      String? expectedSourceStableId,
      String? expectedTargetStableId}) async {
    final db = await database;
    await db.transaction((tx) => mergeLedgerContacts(tx, sourceId, targetId,
        mergedContact: mergedContact,
        expectedSourceStableId: expectedSourceStableId,
        expectedTargetStableId: expectedTargetStableId));
  }

  Future<int> insertGiftEntries(List<Gift> gifts, List<Guest> guests,
      {EntryWriteGuard? guard}) async {
    final db = await database;
    return db.transaction(
        (tx) => insertLedgerEntries(tx, gifts, guests, guard: guard));
  }

  Future<void> setBookClosed(int id, bool closed,
      {String? expectedBookDigest}) async {
    final db = await database;
    await db.transaction((tx) async {
      final books =
          await tx.query('event_books', where: 'id = ?', whereArgs: [id]);
      if (books.isEmpty) throw StateError('活动不存在');
      if (expectedBookDigest != null) {
        final gifts =
            await tx.query('gifts', where: 'eventBookId = ?', whereArgs: [id]);
        if (bookReviewDigest(EventBook.fromMap(books.first),
                gifts.map(Gift.fromMap).toList()) !=
            expectedBookDigest) {
          throw StateError('活动记录已变化，请重新核对');
        }
      }
      await tx.update(
          'event_books',
          {
            'isClosed': closed ? 1 : 0,
            'closedAt': closed ? DateTime.now().toIso8601String() : null
          },
          where: 'id = ?',
          whereArgs: [id]);
    });
  }

  Future<void> updateGiftWithGuest(Gift gift, Guest? guest,
      {EntryWriteGuard? guard}) async {
    validateGift(gift);
    final db = await database;
    await db.transaction((tx) async {
      var savedGift = gift;
      await checkEntryWriteGuard(tx, guard);
      final rows =
          await tx.query('gifts', where: 'id = ?', whereArgs: [gift.id]);
      if (rows.isEmpty) throw StateError('记录不存在');
      assertStableIdentity(gift.stableId, rows.first['stableId']);
      if (guest != null && guest.id == null) {
        final id = await tx.insert('guests', stableMap(guest.toMap()));
        savedGift = gift.copyWith(guestId: id);
      } else if (guest != null) {
        if (guest.id != gift.guestId) throw ArgumentError('联系人身份不一致');
        final existing =
            await tx.query('guests', where: 'id = ?', whereArgs: [guest.id]);
        if (existing.isEmpty) throw StateError('联系人不存在');
        assertStableIdentity(guest.stableId, existing.first['stableId']);
        final next = {...guest.toMap(), 'stableId': existing.first['stableId']};
        if (next.entries.any((e) => existing.first[e.key] != e.value)) {
          await tx
              .update('guests', next, where: 'id = ?', whereArgs: [guest.id]);
        }
      }
      await tx.update(
          'gifts', {...savedGift.toMap(), 'stableId': rows.first['stableId']},
          where: 'id = ?', whereArgs: [gift.id]);
    });
  }

  Future<Gift?> getGiftById(int id) async {
    final db = await database;
    final rows = await db.query('gifts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Gift.fromMap(rows.first);
  }

  Future<void> saveGiftPayment(int id, String method) async {
    final db = await database;
    await db.transaction((tx) async {
      final rows = await tx.query('gifts', where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) throw StateError('记录不存在');
      final gift = Gift.fromMap(rows.first).copyWith(paymentMethod: method);
      validateGift(gift);
      await tx.update('gifts', gift.toMap(), where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> saveGiftAttachments(int id, List<String> ids,
      {List<String>? expectedIds}) async {
    final db = await database;
    await db.transaction((tx) async {
      final rows = await tx.query('gifts', where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) throw StateError('记录不存在');
      final original = Gift.fromMap(rows.first);
      if (expectedIds != null &&
          jsonEncode(original.attachmentIds) != jsonEncode(expectedIds)) {
        throw StateError('凭证已更新，请重新打开');
      }
      final gift = original.copyWith(attachmentIds: ids);
      validateGift(gift);
      await tx.update('gifts', gift.toMap(), where: 'id = ?', whereArgs: [id]);
    });
  }

  // Guest CRUD
  Future<int> insertGuest(Guest guest) async {
    final db = await database;
    if (guest.name.trim().isEmpty) throw ArgumentError('联系人姓名不能为空');
    return await db.insert('guests', stableMap(guest.toMap()));
  }

  Future<List<Guest>> getAllGuests() async {
    final db = await database;
    final maps = await db.query('guests', orderBy: 'name ASC');
    return maps.map((map) => Guest.fromMap(map)).toList();
  }

  Future<Guest?> getGuestById(int id) async {
    final db = await database;
    final maps = await db.query('guests', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Guest.fromMap(maps.first);
  }

  Future<Guest?> getGuestByName(String name) async {
    final db = await database;
    final maps = await db.query('guests', where: 'name = ?', whereArgs: [name]);
    if (maps.length > 1) throw StateError('存在同名联系人，请明确选择');
    if (maps.isEmpty) return null;
    return Guest.fromMap(maps.first);
  }

  Future<int> updateGuest(Guest guest) async {
    final db = await database;
    return updateLedgerEntity(db, 'guests', guest.toMap());
  }

  Future<int> deleteGuest(int id) async {
    final db = await database;
    return db.transaction((tx) async {
      final guest = await tx.query('guests',
          columns: ['id'], where: 'id = ?', whereArgs: [id], limit: 1);
      if (guest.isEmpty) return 0;
      await tx.delete('gifts', where: 'guestId = ?', whereArgs: [id]);
      return tx.delete('guests', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> insertEventBook(EventBook eventBook) async {
    final db = await database;
    return await db.insert('event_books', stableMap(eventBook.toMap()));
  }

  Future<List<EventBook>> getAllEventBooks() async {
    final db = await database;
    final maps =
        await db.query('event_books', orderBy: 'date DESC, createdAt DESC');
    return maps.map((map) => EventBook.fromMap(map)).toList();
  }

  Future<EventBook?> getEventBookById(int id) async {
    final db = await database;
    final maps =
        await db.query('event_books', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return EventBook.fromMap(maps.first);
  }

  Future<int> updateEventBook(EventBook eventBook) async {
    final db = await database;
    return updateLedgerEntity(db, 'event_books', eventBook.toMap(),
        protectBookState: true);
  }

  Future<int> deleteEventBook(int id) async {
    final db = await database;
    return await db.transaction((txn) async {
      await txn.delete('gifts', where: 'eventBookId = ?', whereArgs: [id]);
      return await txn.delete('event_books', where: 'id = ?', whereArgs: [id]);
    });
  }

  // Gift CRUD
  Future<int> insertGift(Gift gift) async {
    final db = await database;
    validateGift(gift);
    return await db.insert('gifts', stableMap(gift.toMap()));
  }

  Future<void> insertGiftsBatch(List<Gift> gifts) async {
    if (gifts.isEmpty) return;
    final db = await database;
    final batch = db.batch();
    for (final gift in gifts) {
      validateGift(gift);
      batch.insert('gifts', stableMap(gift.toMap()));
    }
    await batch.commit(noResult: true);
  }

  Future<GiftListPage> getGiftPage(GiftListQuery query) async {
    final db = await database;
    final clauses = <String>[];
    final arguments = <Object?>[];
    if (query.isReceived != null) {
      clauses.add('gift.isReceived = ?');
      arguments.add(query.isReceived! ? 1 : 0);
    }
    if (query.category != null && query.category != 'all') {
      clauses.add('gift.eventType = ?');
      arguments.add(query.category);
    }
    final search = query.searchQuery.trim();
    if (search.isNotEmpty) {
      clauses.add('''
        (INSTR(LOWER(COALESCE(guest.name, '')), LOWER(?)) > 0 OR
         INSTR(LOWER(COALESCE(gift.note, '')), LOWER(?)) > 0)
      ''');
      arguments
        ..add(search)
        ..add(search);
    }
    final where = clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}';
    final from = search.isEmpty
        ? 'gifts AS gift'
        : 'gifts AS gift LEFT JOIN guests AS guest ON guest.id = gift.guestId';

    var totalCount = 0;
    var totalAmount = 0.0;
    if (query.includeSummary) {
      final summary = await db.rawQuery('''
        SELECT COUNT(*) AS total_count, COALESCE(SUM(gift.amount), 0) AS total_amount
        FROM $from
        $where
      ''', arguments);
      totalCount = (summary.first['total_count'] as num).toInt();
      totalAmount = (summary.first['total_amount'] as num).toDouble();
    }

    final limit = query.limit.clamp(1, 200);
    final offset = query.offset < 0 ? 0 : query.offset;
    final rows = await db.rawQuery('''
      SELECT gift.*
      FROM $from
      $where
      ORDER BY gift.date DESC, gift.id DESC
      LIMIT ? OFFSET ?
    ''', [...arguments, limit, offset]);
    final gifts = rows.map(Gift.fromMap).toList(growable: false);
    final guestIds = gifts.map((gift) => gift.guestId).toSet().toList();
    final guests = guestIds.isEmpty
        ? const <int, Guest>{}
        : {
            for (final row in await db.query(
              'guests',
              where: 'id IN (${List.filled(guestIds.length, '?').join(',')})',
              whereArgs: guestIds,
            ))
              (row['id'] as int): Guest.fromMap(row),
          };

    return GiftListPage(
      query: query,
      gifts: gifts,
      guests: guests,
      totalCount: totalCount,
      totalAmount: totalAmount,
    );
  }

  Future<List<Gift>> getAllGifts() async {
    final db = await database;
    final maps = await db.query('gifts', orderBy: 'date DESC');
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  Future<List<Gift>> getGiftsByGuest(int guestId) async {
    final db = await database;
    final maps = await db.query(
      'gifts',
      where: 'guestId = ?',
      whereArgs: [guestId],
      orderBy: 'date DESC',
    );
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  Future<List<Gift>> getGiftsByEventBook(int eventBookId) async {
    final db = await database;
    final maps = await db.query(
      'gifts',
      where: 'eventBookId = ?',
      whereArgs: [eventBookId],
      orderBy: 'date DESC',
    );
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  Future<List<Gift>> getRecentGifts({int limit = 10}) async {
    final db = await database;
    final maps = await db.query('gifts',
        orderBy: 'id DESC', limit: limit); // 使用 id DESC 确保最新录入的在前
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  Future<int> updateGift(Gift gift) async {
    validateGift(gift);
    final db = await database;
    return updateLedgerEntity(db, 'gifts', gift.toMap());
  }

  Future<int> deleteGift(int id) async {
    final db = await database;
    return await db.delete('gifts', where: 'id = ?', whereArgs: [id]);
  }

  Future<double> getEventBookReceivedTotal(int eventBookId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 1 AND eventBookId = ?',
      [eventBookId],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getEventBookSentTotal(int eventBookId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 0 AND eventBookId = ?',
      [eventBookId],
    );
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<int> getEventBookGiftCount(int eventBookId) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM gifts WHERE eventBookId = ?',
      [eventBookId],
    );
    return (result.first['count'] as int?) ?? 0;
  }

  Future<Map<int, int>> getEventBookGiftCounts(List<int> eventBookIds) async {
    if (eventBookIds.isEmpty) {
      return const <int, int>{};
    }
    final db = await database;
    final placeholders = List.filled(eventBookIds.length, '?').join(',');
    final result = await db.rawQuery(
      'SELECT eventBookId, COUNT(*) as count FROM gifts WHERE eventBookId IN ($placeholders) GROUP BY eventBookId',
      eventBookIds,
    );
    return {
      for (final row in result)
        row['eventBookId'] as int: (row['count'] as num).toInt(),
    };
  }

  // 统计
  Future<double> getTotalReceived({bool includeEventBooks = true}) async {
    final db = await database;
    final result = includeEventBooks
        ? await db.rawQuery(
            'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 1')
        : await db.rawQuery(
            'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 1 AND eventBookId IS NULL');
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<double> getTotalSent({bool includeEventBooks = true}) async {
    final db = await database;
    final result = includeEventBooks
        ? await db.rawQuery(
            'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 0')
        : await db.rawQuery(
            'SELECT SUM(amount) as total FROM gifts WHERE isReceived = 0 AND eventBookId IS NULL');
    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<Map<int, double>> getGuestReceivedTotals(
      {bool includeEventBooks = true}) async {
    final db = await database;
    final result = includeEventBooks
        ? await db.rawQuery(
            'SELECT guestId, SUM(amount) as total FROM gifts WHERE isReceived = 1 GROUP BY guestId')
        : await db.rawQuery(
            'SELECT guestId, SUM(amount) as total FROM gifts WHERE isReceived = 1 AND eventBookId IS NULL GROUP BY guestId');
    return {
      for (var row in result)
        row['guestId'] as int: (row['total'] as num).toDouble()
    };
  }

  Future<Map<int, double>> getGuestSentTotals(
      {bool includeEventBooks = true}) async {
    final db = await database;
    final result = includeEventBooks
        ? await db.rawQuery(
            'SELECT guestId, SUM(amount) as total FROM gifts WHERE isReceived = 0 GROUP BY guestId')
        : await db.rawQuery(
            'SELECT guestId, SUM(amount) as total FROM gifts WHERE isReceived = 0 AND eventBookId IS NULL GROUP BY guestId');
    return {
      for (var row in result)
        row['guestId'] as int: (row['total'] as num).toDouble()
    };
  }

  Future<void> saveGiftWithGuest(Gift gift, Guest guest) async {
    await insertGiftEntries([gift], [guest]);
  }

  // 还礼追踪查询方法

  /// 获取未还清单：收礼且未还的记录
  Future<List<Gift>> getUnreturnedGifts({bool includeEventBooks = true}) async {
    final db = await database;
    final where = includeEventBooks
        ? 'isReceived = 1 AND isReturned = 0'
        : 'isReceived = 1 AND isReturned = 0 AND eventBookId IS NULL';
    final maps = await db.query('gifts', where: where, orderBy: 'date DESC');
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  /// 获取待收清单：送礼且未收的记录
  Future<List<Gift>> getPendingReceipts({bool includeEventBooks = true}) async {
    final db = await database;
    final where = includeEventBooks
        ? 'isReceived = 0 AND isReturned = 0'
        : 'isReceived = 0 AND isReturned = 0 AND eventBookId IS NULL';
    final maps = await db.query('gifts', where: where, orderBy: 'date DESC');
    return maps.map((map) => Gift.fromMap(map)).toList();
  }

  /// 更新还礼状态
  Future<int> updateReturnStatus(int giftId,
      {required bool isReturned, int? relatedRecordId}) async {
    final db = await database;
    return db.transaction((tx) async {
      final currentRow = await tx.query('gifts',
          where: 'id = ?', whereArgs: [giftId], limit: 1);
      if (currentRow.isEmpty) throw StateError('礼金记录不存在');
      final current = Gift.fromMap(currentRow.single);

      if (relatedRecordId != null) {
        if (!isReturned || relatedRecordId == giftId) {
          throw StateError('关联记录状态无效');
        }
        final rows = await tx.query('gifts',
            where: 'id IN (?,?)', whereArgs: [giftId, relatedRecordId]);
        if (rows.length != 2) throw StateError('关联记录不存在');
        final giftsById = {
          for (final row in rows) row['id'] as int: Gift.fromMap(row)
        };
        final partner = giftsById[relatedRecordId]!;
        if (current.guestId != partner.guestId ||
            current.isReceived == partner.isReceived) {
          throw StateError('只能关联同一联系人的收礼和送礼');
        }
        if ((current.relatedRecordId != null &&
                current.relatedRecordId != relatedRecordId) ||
            (partner.relatedRecordId != null &&
                partner.relatedRecordId != giftId)) {
          throw StateError('记录已经关联其他往来');
        }
        final updated = await tx.update(
            'gifts', {'isReturned': 1, 'relatedRecordId': relatedRecordId},
            where: 'id = ?', whereArgs: [giftId]);
        await tx.update('gifts', {'isReturned': 1, 'relatedRecordId': giftId},
            where: 'id = ?', whereArgs: [relatedRecordId]);
        return updated;
      }

      final previousId = current.relatedRecordId;
      final updated = await tx.update(
          'gifts', {'isReturned': isReturned ? 1 : 0, 'relatedRecordId': null},
          where: 'id = ?', whereArgs: [giftId]);
      if (previousId != null) {
        final previousRow = await tx.query('gifts',
            where: 'id = ?', whereArgs: [previousId], limit: 1);
        if (previousRow.isNotEmpty) {
          final previous = Gift.fromMap(previousRow.single);
          if (previous.relatedRecordId == giftId) {
            await tx.update('gifts', {'relatedRecordId': null, 'isReturned': 0},
                where: 'id = ?', whereArgs: [previousId]);
          }
        }
      }
      return updated;
    });
  }

  /// 增加提醒计数
  Future<int> incrementRemindedCount(int giftId) async {
    final db = await database;
    return await db.rawUpdate(
      'UPDATE gifts SET remindedCount = remindedCount + 1 WHERE id = ?',
      [giftId],
    );
  }

  /// 关联两条记录
  Future<void> linkGiftRecords(int giftId1, int giftId2) async {
    if (giftId1 == giftId2) throw ArgumentError('不能关联同一条记录');
    final db = await database;
    await db.transaction((tx) async {
      final rows = await tx
          .query('gifts', where: 'id IN (?,?)', whereArgs: [giftId1, giftId2]);
      if (rows.length != 2) throw StateError('关联记录不存在');
      final gifts = rows.map(Gift.fromMap).toList();
      if (gifts[0].guestId != gifts[1].guestId ||
          gifts[0].isReceived == gifts[1].isReceived) {
        throw StateError('只能关联同一联系人的收礼和送礼');
      }
      if (gifts.any((g) =>
          g.relatedRecordId != null &&
          g.relatedRecordId != giftId1 &&
          g.relatedRecordId != giftId2)) {
        throw StateError('记录已经关联其他往来');
      }
      await tx.update('gifts', {'relatedRecordId': giftId2, 'isReturned': 1},
          where: 'id = ?', whereArgs: [giftId1]);
      await tx.update('gifts', {'relatedRecordId': giftId1, 'isReturned': 1},
          where: 'id = ?', whereArgs: [giftId2]);
    });
  }

  /// 获取待处理记录数量
  Future<int> getPendingCount({bool includeEventBooks = true}) async {
    final db = await database;
    final result = includeEventBooks
        ? await db.rawQuery(
            'SELECT COUNT(*) as count FROM gifts WHERE isReturned = 0')
        : await db.rawQuery(
            'SELECT COUNT(*) as count FROM gifts WHERE isReturned = 0 AND eventBookId IS NULL');
    return (result.first['count'] as int?) ?? 0;
  }

  // ==================== SQL 聚合查询优化 ====================

  /// 按月份通过 SQL 聚合收礼/送礼总额，避免加载明细后逐条求和。
  Future<Map<String, double>> getMonthlyStats(int year, int month) async {
    final db = await database;
    final startDate = DateTime(year, month, 1).toIso8601String();
    final endDate = DateTime(year, month + 1, 1).toIso8601String();

    final result = await db.rawQuery('''
      SELECT
        SUM(CASE WHEN isReceived = 1 THEN amount ELSE 0 END) as received,
        SUM(CASE WHEN isReceived = 0 THEN amount ELSE 0 END) as sent
      FROM gifts
      WHERE date >= ? AND date < ?
    ''', [startDate, endDate]);

    return {
      'received': (result.first['received'] as num?)?.toDouble() ?? 0.0,
      'sent': (result.first['sent'] as num?)?.toDouble() ?? 0.0,
    };
  }

  /// 获取最常见的金额（SQL 聚合查询）
  Future<double?> getMostCommonAmount() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT amount, COUNT(*) as count
      FROM gifts
      GROUP BY amount
      ORDER BY count DESC
      LIMIT 1
    ''');

    if (result.isEmpty) return null;
    return (result.first['amount'] as num?)?.toDouble();
  }

  /// 获取最频繁的联系人（SQL 聚合查询）
  Future<Map<String, dynamic>?> getMostFrequentContact() async {
    final db = await database;
    final result = await db.rawQuery('''
      SELECT guestId, COUNT(*) as count
      FROM gifts
      WHERE guestId IS NOT NULL
      GROUP BY guestId
      ORDER BY count DESC
      LIMIT 1
    ''');

    if (result.isEmpty) return null;
    return {
      'guestId': result.first['guestId'] as int,
      'count': result.first['count'] as int,
    };
  }

  /// 按年份统计（SQL 聚合查询）
  Future<Map<String, double>> getYearlyStats(int year) async {
    final db = await database;
    final startDate = DateTime(year, 1, 1).toIso8601String();
    final endDate = DateTime(year + 1, 1, 1).toIso8601String();

    final result = await db.rawQuery('''
      SELECT
        SUM(CASE WHEN isReceived = 1 THEN amount ELSE 0 END) as received,
        SUM(CASE WHEN isReceived = 0 THEN amount ELSE 0 END) as sent,
        COUNT(*) as total_count
      FROM gifts
      WHERE date >= ? AND date < ?
    ''', [startDate, endDate]);

    return {
      'received': (result.first['received'] as num?)?.toDouble() ?? 0.0,
      'sent': (result.first['sent'] as num?)?.toDouble() ?? 0.0,
      'count': (result.first['total_count'] as num?)?.toDouble() ?? 0.0,
    };
  }

  /// 从 SQLite 读取聚合结果和有限详情，避免在 UI isolate 构造全量记录。
  Future<StatisticsOverview> getStatisticsOverview({
    required int? selectedYear,
    required String? selectedCategory,
    int recentLimit = 12,
  }) async =>
      NativeStatisticsQueries(await database).loadOverview(
        selectedYear: selectedYear,
        selectedCategory: selectedCategory,
        recentLimit: recentLimit,
      );
}

final nativeDb = NativeDatabaseService();
