import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../models/guest.dart';
import '../../models/gift.dart';
import '../../models/ledger/model_values.dart';
import 'ledger_snapshot.dart';
import 'entry_review.dart';
import '../../models/event_book.dart';

Future<void> checkEntryWriteGuard(
    DatabaseExecutor db, EntryWriteGuard? guard) async {
  if (guard == null) return;
  for (final id in guard.books.keys) {
    final books =
        await db.query('event_books', where: 'id = ?', whereArgs: [id]);
    final gifts =
        await db.query('gifts', where: 'eventBookId = ?', whereArgs: [id]);
    guard.checkBook(id, books.isEmpty ? null : EventBook.fromMap(books.first),
        gifts.map(Gift.fromMap).toList());
  }
  for (final id in guard.records.keys) {
    final gifts = await db.query('gifts', where: 'id = ?', whereArgs: [id]);
    guard.checkRecord(id, gifts.isEmpty ? null : Gift.fromMap(gifts.first));
  }
}

Future<void> upgradeLedgerV5(DatabaseExecutor db) async {
  // 旧版删除礼金没有清除反向关联；保留修复记录后仅清断链，不改变已还标记。
  await db.execute('''CREATE TABLE IF NOT EXISTS ledger_migration_repairs (
    giftId INTEGER PRIMARY KEY, oldRelatedRecordId INTEGER NOT NULL)''');
  await db.execute('''INSERT OR IGNORE INTO ledger_migration_repairs
    SELECT id,relatedRecordId FROM gifts WHERE relatedRecordId IS NOT NULL
      AND (relatedRecordId=id OR relatedRecordId NOT IN (SELECT id FROM gifts))''');
  await db.execute('''UPDATE gifts SET relatedRecordId=NULL
    WHERE id IN (SELECT giftId FROM ledger_migration_repairs)''');
  for (final table in ['guests', 'gifts', 'event_books']) {
    await db.execute('ALTER TABLE $table ADD COLUMN stableId TEXT');
    await db.execute(
        "UPDATE $table SET stableId = lower(hex(randomblob(16))) WHERE stableId IS NULL");
    await db
        .execute('CREATE UNIQUE INDEX idx_${table}_stable ON $table(stableId)');
  }
  await db.execute(
      "ALTER TABLE guests ADD COLUMN aliases TEXT NOT NULL DEFAULT '[]'");
  await db.execute(
      "ALTER TABLE gifts ADD COLUMN paymentMethod TEXT NOT NULL DEFAULT 'unknown'");
  await db.execute(
      "ALTER TABLE gifts ADD COLUMN attachmentIds TEXT NOT NULL DEFAULT '[]'");
  await db.execute(
      'ALTER TABLE event_books ADD COLUMN isClosed INTEGER NOT NULL DEFAULT 0');
  await db.execute('ALTER TABLE event_books ADD COLUMN closedAt TEXT');
  await installLedgerGuards(db);
}

/// SQLite触发器使旧入口、批量入口和新增服务使用相同封账约束。
Future<void> installLedgerGuards(DatabaseExecutor db) async {
  const closedNew =
      'EXISTS(SELECT 1 FROM event_books WHERE id = NEW.eventBookId AND isClosed = 1)';
  const closedOld =
      'EXISTS(SELECT 1 FROM event_books WHERE id = OLD.eventBookId AND isClosed = 1)';
  for (final operation in ['INSERT', 'UPDATE', 'DELETE']) {
    final condition = operation == 'INSERT'
        ? closedNew
        : operation == 'DELETE'
            ? closedOld
            : '($closedOld OR $closedNew)';
    await db.execute("""
      CREATE TRIGGER IF NOT EXISTS guard_gifts_${operation.toLowerCase()}
      BEFORE $operation ON gifts WHEN $condition
      BEGIN SELECT RAISE(ABORT, '活动已封账，请先重新开启'); END
    """);
  }
  for (final operation in ['UPDATE', 'DELETE']) {
    await db.execute("""
      CREATE TRIGGER IF NOT EXISTS guard_guests_${operation.toLowerCase()}
      BEFORE $operation ON guests
      WHEN EXISTS(SELECT 1 FROM gifts g JOIN event_books b ON g.eventBookId=b.id
                  WHERE g.guestId=OLD.id AND b.isClosed=1)
      BEGIN SELECT RAISE(ABORT, '联系人关联已封账活动'); END
    """);
  }
  await db.execute("""
    CREATE TRIGGER IF NOT EXISTS guard_book_delete BEFORE DELETE ON event_books
    WHEN OLD.isClosed=1 BEGIN SELECT RAISE(ABORT, '活动已封账'); END
  """);
  await db.execute("""
    CREATE TRIGGER IF NOT EXISTS guard_book_update BEFORE UPDATE ON event_books
    WHEN OLD.isClosed=1 AND (
      NEW.name IS NOT OLD.name OR NEW.type IS NOT OLD.type OR NEW.date IS NOT OLD.date
      OR NEW.note IS NOT OLD.note OR NEW.lunarDate IS NOT OLD.lunarDate
      OR NEW.createdAt IS NOT OLD.createdAt OR NEW.stableId IS NOT OLD.stableId)
    BEGIN SELECT RAISE(ABORT, '活动已封账'); END
  """);
  await db.execute("""
    CREATE TRIGGER IF NOT EXISTS guard_related_delete BEFORE DELETE ON gifts
    BEGIN UPDATE gifts SET relatedRecordId=NULL,isReturned=0
      WHERE relatedRecordId=OLD.id AND id!=OLD.id; END
  """);
  for (final operation in ['INSERT', 'UPDATE']) {
    await db.execute("""
      CREATE TRIGGER IF NOT EXISTS guard_gift_refs_${operation.toLowerCase()}
      BEFORE $operation ON gifts WHEN
        NOT EXISTS(SELECT 1 FROM guests WHERE id=NEW.guestId)
        OR (NEW.eventBookId IS NOT NULL AND NOT EXISTS(SELECT 1 FROM event_books WHERE id=NEW.eventBookId))
        OR NEW.amount <= 0 OR NEW.amount > 999999999.99
      BEGIN SELECT RAISE(ABORT, '礼金引用或金额无效'); END
    """);
  }
}

Map<String, dynamic> stableMap(Map<String, dynamic> row) => {
      ...row,
      'stableId': row['stableId'] ?? newStableId(),
    };

Future<Map<String, dynamic>> readLedgerSnapshot(DatabaseExecutor db) async {
  final sequences = {
    for (final row in await db.query('sqlite_sequence'))
      row['name']: (row['seq'] as int) + 1
  };
  return {
    'version': 3,
    'guests': await db.query('guests', orderBy: 'id'),
    'eventBooks': await db.query('event_books', orderBy: 'id'),
    'gifts': await db.query('gifts', orderBy: 'id'),
    'nextIds': {
      'guests': sequences['guests'] ?? 1,
      'eventBooks': sequences['event_books'] ?? 1,
      'gifts': sequences['gifts'] ?? 1
    },
  };
}

Future<void> commitLedgerSnapshot(
    DatabaseExecutor db, Map<String, dynamic> input,
    {String? expectedDigest}) async {
  final next = normalizeSnapshot(input);
  final current = await readLedgerSnapshot(db);
  if (expectedDigest != null && snapshotDigest(current) != expectedDigest) {
    throw StateError('账本已变化，请重新预检');
  }
  assertClosedHistoryUnchanged(current, next);
  const tables = {
    'guests': 'guests',
    'eventBooks': 'event_books',
    'gifts': 'gifts'
  };
  // 先删失去引用的礼金，后删联系人/活动；整段位于同一SQLite事务内。
  for (final key in ['gifts', 'guests', 'eventBooks']) {
    final desired = snapshotRows(next, key).map((r) => r['id']).toSet();
    for (final row in snapshotRows(current, key)) {
      if (!desired.contains(row['id'])) {
        await db.delete(tables[key]!, where: 'id = ?', whereArgs: [row['id']]);
      }
    }
  }
  final closeAfter = <Map<String, dynamic>>[];
  for (final key in ['guests', 'eventBooks', 'gifts']) {
    final old = {for (final row in snapshotRows(current, key)) row['id']: row};
    for (final row in snapshotRows(next, key)) {
      if (old.containsKey(row['id'])) {
        if (jsonEncode(old[row['id']]) == jsonEncode(row)) continue;
        // 键顺序可能来自不同格式，逐字段比较以免对封账记录发出无效UPDATE。
        if (old[row['id']]!.length == row.length &&
            row.entries.every((e) => old[row['id']]![e.key] == e.value))
          continue;
        await db
            .update(tables[key]!, row, where: 'id = ?', whereArgs: [row['id']]);
      } else {
        final value = Map<String, dynamic>.from(row);
        if (key == 'eventBooks' && row['isClosed'] == 1) {
          value['isClosed'] = 0;
          closeAfter.add(row);
        }
        await db.insert(tables[key]!, value);
      }
    }
  }
  for (final book in closeAfter) {
    await db.update(
        'event_books', {'isClosed': 1, 'closedAt': book['closedAt']},
        where: 'id = ?', whereArgs: [book['id']]);
  }
  // 恢复保留历史ID高水位，空集合也不重新分配已使用的身份。
  final desired = next['nextIds'] as Map;
  final previous = current['nextIds'] as Map;
  for (final key in ledgerCollections) {
    final target = (desired[key] as int) > (previous[key] as int)
        ? (desired[key] as int) - 1
        : (previous[key] as int) - 1;
    final changed = await db.rawUpdate(
        'UPDATE sqlite_sequence SET seq=MAX(seq,?) WHERE name=?',
        [target, tables[key]]);
    if (changed == 0)
      await db.insert('sqlite_sequence', {'name': tables[key], 'seq': target});
  }
}

Future<void> mergeLedgerContacts(
    DatabaseExecutor db, int sourceId, int targetId,
    {Guest? mergedContact,
    String? expectedSourceStableId,
    String? expectedTargetStableId}) async {
  if (sourceId == targetId) throw ArgumentError('不能合并同一个联系人');
  final rows = await db
      .query('guests', where: 'id IN (?,?)', whereArgs: [sourceId, targetId]);
  if (rows.length != 2) throw StateError('联系人已不存在');
  final source = Guest.fromMap(rows.firstWhere((r) => r['id'] == sourceId));
  final target = Guest.fromMap(rows.firstWhere((r) => r['id'] == targetId));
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
  await db
      .update('guests', merged.toMap(), where: 'id = ?', whereArgs: [targetId]);
  await db.update('gifts', {'guestId': targetId},
      where: 'guestId = ?', whereArgs: [sourceId]);
  await db.delete('guests', where: 'id = ?', whereArgs: [sourceId]);
}

Future<int> insertLedgerEntries(
    DatabaseExecutor db, List<Gift> gifts, List<Guest> guests,
    {EntryWriteGuard? guard}) async {
  await checkEntryWriteGuard(db, guard);
  if (gifts.length != guests.length) throw ArgumentError('联系人和记录数量不一致');
  await _validateExistingGuests(db, guests);
  final insertedIds = <String, int>{};
  for (var i = 0; i < gifts.length; i++) {
    validateGift(gifts[i]);
    final guest = guests[i];
    int id;
    if (guest.id != null) {
      id = guest.id!;
    } else {
      if (guest.name.trim().isEmpty) throw ArgumentError('联系人姓名不能为空');
      id = guest.stableId == null
          ? await db.insert('guests', stableMap(guest.toMap()))
          : insertedIds[guest.stableId] ??
              await db.insert('guests', stableMap(guest.toMap()));
      if (guest.stableId != null) insertedIds[guest.stableId!] = id;
    }
    final inserted = await db.insert(
        'gifts', stableMap(gifts[i].copyWith(guestId: id, id: null).toMap()));
    final related = gifts[i].relatedRecordId;
    if (related != null) {
      final rows =
          await db.query('gifts', where: 'id = ?', whereArgs: [related]);
      if (rows.isEmpty) throw StateError('关联记录不存在');
      final source = Gift.fromMap(rows.first);
      if (source.guestId != id ||
          source.isReceived == gifts[i].isReceived ||
          source.isReturned ||
          source.relatedRecordId != null) {
        throw StateError('关联记录身份、方向或状态已变化');
      }
      await db.update('gifts', {'relatedRecordId': inserted, 'isReturned': 1},
          where: 'id = ?', whereArgs: [related]);
      await db.update('gifts', {'isReturned': 1},
          where: 'id = ?', whereArgs: [inserted]);
    }
  }
  return gifts.length;
}

Future<void> _validateExistingGuests(
    DatabaseExecutor db, List<Guest> guests) async {
  final expected = <int, String?>{};
  for (final guest in guests.where((g) => g.id != null)) {
    if (expected[guest.id] != null && guest.stableId != null)
      assertStableIdentity(guest.stableId, expected[guest.id]);
    expected[guest.id!] = guest.stableId ?? expected[guest.id];
  }
  final ids = expected.keys.toList();
  // 每个身份只校验一次；分块避免旧SQLite的绑定参数数量限制。
  const chunkSize = 500;
  for (var offset = 0; offset < ids.length; offset += chunkSize) {
    final end =
        offset + chunkSize < ids.length ? offset + chunkSize : ids.length;
    final chunk = ids.sublist(offset, end);
    final placeholders = List.filled(chunk.length, '?').join(',');
    final found = await db.query('guests',
        columns: ['id', 'stableId'],
        where: 'id IN ($placeholders)',
        whereArgs: chunk);
    if (found.length != chunk.length) throw StateError('所选联系人已不存在');
    final identities = {for (final row in found) row['id']: row['stableId']};
    for (final id in chunk) {
      assertStableIdentity(expected[id], identities[id]);
    }
  }
}

Future<int> updateLedgerEntity(
        Database db, String table, Map<String, dynamic> values,
        {bool protectBookState = false}) =>
    db.transaction((tx) async {
      final rows = await tx.query(table,
          columns: ['id', 'stableId'],
          where: 'id = ?',
          whereArgs: [values['id']]);
      if (rows.isEmpty) return 0;
      assertStableIdentity(
          values['stableId'] as String?, rows.first['stableId']);
      final update = Map<String, dynamic>.from(values)..remove('stableId');
      if (protectBookState) {
        update.remove('isClosed');
        update.remove('closedAt');
      }
      return tx
          .update(table, update, where: 'id = ?', whereArgs: [values['id']]);
    });
