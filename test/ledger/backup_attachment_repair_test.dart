import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/attachments/attachment_store.dart';
import 'package:gift_ledger/services/backup/backup_service.dart';
import 'backup_planner_test.dart' show sampleBackup;
import 'backup_service_test.dart' show MemoryLedger;
import 'attachment_store_test.dart'
    show MemoryAttachmentBackend, receiptFixture;

void main() {
  testWidgets('已有账本缺图时同一备份修复凭证且不重复添加礼金', (tester) async {
    await tester.runAsync(() async {
      final image = await receiptFixture();
      final source = AttachmentStore(backend: MemoryAttachmentBackend());
      final id = await source.addImage(image);
      final input = sampleBackup();
      (input['gifts'] as List).first['attachmentIds'] = jsonEncode([id]);
      final ledger = MemoryLedger()..data = input;
      final destination = AttachmentStore(backend: MemoryAttachmentBackend());
      final entries = await source.exportEntries([id]);
      final bytes = Uint8List.fromList(
          utf8.encode(jsonEncode({...input, 'attachments': entries})));
      Map? savedSnapshot;
      final service = BackupService(
          ledger: ledger,
          attachments: destination,
          snapshotWriter: (bytes) async {
            savedSnapshot = jsonDecode(utf8.decode(bytes)) as Map;
            return 'memory:snapshot';
          });
      final plan = await service.preview(bytes);
      expect(plan.newGifts, 0);
      expect(plan.repairableAttachmentIds, [id]);
      expect(plan.hasChanges, isTrue);
      final result = await service.apply(plan);
      expect(result.repairedAttachments, 1);
      expect(await destination.loadOriginal(id), orderedEquals(image));
      expect((ledger.data['gifts'] as List).length, 2);
      expect(savedSnapshot!['missingAttachmentIds'], isEmpty);
      expect((savedSnapshot!['attachments'] as Map).containsKey(id), isTrue);
      expect(ledger.writes, 1);
    });
  });

  testWidgets('无法补足的旧附件明确记录缺失，不阻止无关备份恢复', (tester) async {
    await tester.runAsync(() async {
      final source = AttachmentStore(backend: MemoryAttachmentBackend());
      final id = await source.addImage(await receiptFixture());
      final current = sampleBackup();
      (current['gifts'] as List).first['attachmentIds'] = jsonEncode([id]);
      final ledger = MemoryLedger()..data = current;
      final incoming = sampleBackup();
      for (final key in ['guests', 'eventBooks', 'gifts']) {
        for (final row in incoming[key] as List) {
          row['stableId'] = 'another-${row['stableId']}';
        }
      }
      Map? saved;
      final service = BackupService(
          ledger: ledger,
          attachments: AttachmentStore(backend: MemoryAttachmentBackend()),
          snapshotWriter: (bytes) async {
            saved = jsonDecode(utf8.decode(bytes)) as Map;
            return 'memory:snapshot';
          });
      final plan = await service
          .preview(Uint8List.fromList(utf8.encode(jsonEncode(incoming))));
      expect(plan.missingAttachmentIds, [id]);
      await service.apply(plan, acknowledgeSameNames: true);
      expect(saved!['missingAttachmentIds'], [id]);
      expect(saved!['exportMode'], 'recovery_snapshot');
      expect((ledger.data['gifts'] as List).length, 4);
    });
  });
}
