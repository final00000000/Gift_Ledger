import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/backup/backup_service.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';
import 'backup_planner_test.dart' show emptyBackup, sampleBackup;

class MemoryLedger extends LedgerService {
  Map<String, dynamic> data = emptyBackup();
  int writes = 0;
  bool failCommit = false;
  @override
  Future<Map<String, dynamic>> exportSnapshot() async => data;
  @override
  Future<void> applyMergedSnapshot(
      String expectedDigest, Map<String, dynamic> snapshot) async {
    if (failCommit || snapshotDigest(data) != expectedDigest)
      throw StateError('提交被拒绝');
    writes++;
    data = snapshot;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = Uint8List.fromList(utf8.encode(jsonEncode(sampleBackup())));
  test('快照失败时不写库', () async {
    final ledger = MemoryLedger();
    final service = BackupService(
        ledger: ledger,
        snapshotWriter: (_) async => throw StateError('快照磁盘已满'));
    final plan = await service.preview(bytes);
    await expectLater(service.apply(plan), throwsStateError);
    expect(ledger.writes, 0);
  });
  test('快照先落盘、提交一次，旧预览不能重复点击写入', () async {
    final ledger = MemoryLedger();
    var saved = false;
    final service = BackupService(
        ledger: ledger,
        snapshotWriter: (bytes) async {
          expect(ledger.writes, 0);
          expect((jsonDecode(utf8.decode(bytes))['gifts'] as List), isEmpty);
          saved = true;
          return 'memory:snapshot';
        });
    final plan = await service.preview(bytes);
    final result = await service.apply(plan);
    expect(saved, isTrue);
    expect(ledger.writes, 1);
    expect(result.snapshotLocation, 'memory:snapshot');
    await expectLater(service.apply(plan), throwsStateError);
    expect(ledger.writes, 1);
  });
  test('预检后数据变化必须重新预检', () async {
    final ledger = MemoryLedger();
    final service = BackupService(
        ledger: ledger,
        snapshotWriter: (_) async => throw StateError('不应到达快照步骤'));
    final plan = await service.preview(bytes);
    ledger.data = sampleBackup();
    await expectLater(service.apply(plan), throwsStateError);
    expect(ledger.writes, 0);
  });
  test('事务提交失败时保留原账本', () async {
    final ledger = MemoryLedger()..failCommit = true;
    final service = BackupService(
        ledger: ledger, snapshotWriter: (_) async => 'memory:snapshot');
    final plan = await service.preview(bytes);
    await expectLater(service.apply(plan), throwsStateError);
    expect(ledger.data['gifts'], isEmpty);
    expect(ledger.writes, 0);
  });
}
