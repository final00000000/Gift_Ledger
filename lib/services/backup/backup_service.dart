import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import '../attachments/attachment_store.dart';
import '../ledger/ledger_service.dart';
import '../ledger/ledger_snapshot.dart';
import 'backup_plan.dart';
import 'backup_planner.dart';
import 'backup_validation.dart';
import 'recovery_snapshot_io.dart'
    if (dart.library.js_interop) 'recovery_snapshot_web.dart' as files;

typedef SnapshotWriter = Future<String> Function(Uint8List bytes);

class BackupService {
  BackupService(
      {LedgerService? ledger,
      AttachmentStore? attachments,
      SnapshotWriter? snapshotWriter})
      : _ledger = ledger ?? LedgerService(),
        _attachments = attachments ?? AttachmentStore(),
        _snapshotWriter = snapshotWriter ?? files.saveRecoverySnapshot;

  final LedgerService _ledger;
  final AttachmentStore _attachments;
  final SnapshotWriter _snapshotWriter;
  bool _applying = false;
  final _usedPlans = <BackupPlan>{};

  Future<BackupPlan> preview(Uint8List bytes) async {
    final current = await _ledger.exportSnapshot();
    final plan = await compute(_preview, (bytes, current));
    await _attachments.validateEntries(plan.attachmentEntries);
    final missing = await _attachments
        .missingOrDamagedIds(attachmentIds(backupRows(current, 'gifts')));
    return plan.withAttachmentStatus(
      repairable: missing.where(plan.attachmentEntries.containsKey).toList(),
      missing: missing
          .where((id) => !plan.attachmentEntries.containsKey(id))
          .toList(),
    );
  }

  Future<Uint8List> exportBytes() async =>
      _encodeFull(await _ledger.exportSnapshot());

  Future<Uint8List> _encodeFull(Map<String, dynamic> snapshot) async {
    final refs = attachmentIds(backupRows(snapshot, 'gifts'));
    final entries = await _attachments.exportEntries(refs);
    return compute(_encode, {
      ...snapshot,
      'version': 3,
      'exportMode': 'full_backup',
      'exportDate': DateTime.now().toUtc().toIso8601String(),
      'attachments': entries,
    });
  }

  Future<BackupApplyResult> apply(BackupPlan plan,
      {bool acknowledgeSameNames = false}) async {
    if (_applying || _usedPlans.contains(plan)) {
      throw StateError('此恢复正在执行或已完成，请重新预检');
    }
    if (!plan.canApply ||
        (plan.possibleDuplicates > 0 && !acknowledgeSameNames)) {
      throw StateError('请先处理预检问题并确认同名联系人作为不同身份保留');
    }
    _applying = true;
    try {
      final current = await _ledger.exportSnapshot();
      if (snapshotDigest(current) != plan.expectedDigest) {
        throw StateError('账本已变化，请重新预检后恢复');
      }
      final missing = await _attachments
          .missingOrDamagedIds(attachmentIds(backupRows(current, 'gifts')));
      final repairable =
          missing.where(plan.attachmentEntries.containsKey).toSet();
      if (!plan.hasChanges && repairable.isEmpty) {
        return BackupApplyResult('', plan);
      }
      // 缺图不能阻止修复：可信备份可补足快照，无法补足的引用明确写入缺失清单。
      final location = await _snapshotWriter(
          await _encodeRecovery(current, plan.attachmentEntries, missing));
      final stage =
          await _attachments.stageImportEntries(plan.attachmentEntries);
      try {
        await _ledger.applyMergedSnapshot(
            plan.expectedDigest, plan.mergedSnapshot);
      } catch (_) {
        await stage.rollback();
        rethrow;
      }
      await stage.commit();
      _usedPlans.add(plan);
      return BackupApplyResult(location, plan,
          repairedAttachments: repairable.length);
    } finally {
      _applying = false;
    }
  }

  Future<Uint8List> _encodeRecovery(Map<String, dynamic> current,
      Map<String, dynamic> incoming, Set<String> missing) async {
    final refs = attachmentIds(backupRows(current, 'gifts'));
    final entries = await _attachments.exportEntries(refs.difference(missing));
    for (final id in missing) {
      if (incoming.containsKey(id)) entries[id] = incoming[id];
    }
    await _attachments.validateEntries(entries);
    return compute(_encode, {
      ...current,
      'version': 3,
      'exportMode': 'recovery_snapshot',
      'exportDate': DateTime.now().toUtc().toIso8601String(),
      'attachments': entries,
      'missingAttachmentIds':
          missing.where((id) => !entries.containsKey(id)).toList(),
      'repairedFromBackupIds': missing.where(incoming.containsKey).toList(),
    });
  }

  Future<Uint8List?> lastRecoveryBytes() => files.readRecoverySnapshot();
  Future<Uint8List> readPath(String path) => files.readBackupPath(path);
}

BackupPlan _preview((Uint8List, Map<String, dynamic>) input) =>
    const BackupPlanner().preview(input.$1, input.$2);

Uint8List _encode(Map<String, dynamic> snapshot) {
  final bytes = Uint8List.fromList(utf8.encode(jsonEncode(snapshot)));
  if (bytes.length > maxBackupBytes) {
    throw const FormatException('完整备份超过 32 MB，请先减少凭证数量或图片大小');
  }
  return bytes;
}
