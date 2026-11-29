import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/ledger/native_ledger.dart';
import 'package:sqflite/sqflite.dart';

class CountingExecutor implements DatabaseExecutor {
  final Set<int> existingIds;
  final queries = <List<Object?>>[];
  int inserts = 0;

  CountingExecutor(this.existingIds);

  @override
  Future<List<Map<String, Object?>>> query(String table,
      {bool? distinct,
      List<String>? columns,
      String? where,
      List<Object?>? whereArgs,
      String? groupBy,
      String? having,
      String? orderBy,
      int? limit,
      int? offset}) async {
    queries.add(List.of(whereArgs!));
    return whereArgs
        .where((id) => existingIds.contains(id))
        .map((id) => <String, Object?>{'id': id})
        .toList();
  }

  @override
  Future<int> insert(String table, Map<String, Object?> values,
          {String? nullColumnHack,
          ConflictAlgorithm? conflictAlgorithm}) async =>
      ++inserts;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Gift record(int id) => Gift(
    guestId: id,
    amount: 100,
    isReceived: true,
    eventType: '婚礼',
    date: DateTime(2026));
Guest contact(int id) => Guest(id: id, name: '宾客$id', relationship: '朋友');

void main() {
  test('5000条同联系人记录只校验身份一次', () async {
    final db = CountingExecutor({1});
    final count = await insertLedgerEntries(
        db,
        List.generate(5000, (_) => record(1)),
        List.generate(5000, (_) => contact(1)));
    expect(count, 5000);
    expect(db.queries, [
      [1]
    ]);
    expect(db.inserts, 5000);
  });

  test('不同联系人分块校验，缺失身份在任何写入前失败', () async {
    final db = CountingExecutor(Set.from(List.generate(600, (i) => i + 1)));
    final gifts = List.generate(601, (i) => record(i + 1));
    final guests = List.generate(601, (i) => contact(i + 1));
    await expectLater(insertLedgerEntries(db, gifts, guests), throwsStateError);
    expect(db.queries.map((ids) => ids.length), [500, 101]);
    expect(db.inserts, 0);
  });
}
