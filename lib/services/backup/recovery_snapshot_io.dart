import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lastSnapshotKey = 'ledger_last_recovery_snapshot';

Future<String> saveRecoverySnapshot(Uint8List bytes) async {
  final root = await getApplicationSupportDirectory();
  final directory = Directory('${root.path}/recovery_snapshots');
  await directory.create(recursive: true);
  final file =
      File('${directory.path}/${DateTime.now().microsecondsSinceEpoch}.json');
  await file.writeAsBytes(bytes, flush: true);
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(_lastSnapshotKey, file.path)) {
    throw const FileSystemException('无法登记恢复前快照');
  }
  return file.path;
}

Future<Uint8List?> readRecoverySnapshot() async {
  final prefs = await SharedPreferences.getInstance();
  final path = prefs.getString(_lastSnapshotKey);
  if (path == null) return null;
  return File(path).readAsBytes();
}

Future<Uint8List> readBackupPath(String path) => File(path).readAsBytes();
