import 'dart:convert';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';

const _snapshotKey = 'ledger_recovery_snapshot_v3';

Future<String> saveRecoverySnapshot(Uint8List bytes) async {
  final prefs = await SharedPreferences.getInstance();
  if (!await prefs.setString(_snapshotKey, utf8.decode(bytes))) {
    throw StateError('浏览器存储空间不足，未执行恢复');
  }
  return '本机浏览器中的恢复前快照';
}

Future<Uint8List?> readRecoverySnapshot() async {
  final prefs = await SharedPreferences.getInstance();
  final value = prefs.getString(_snapshotKey);
  return value == null ? null : Uint8List.fromList(utf8.encode(value));
}

Future<Uint8List> readBackupPath(String path) =>
    Future.error(UnsupportedError('浏览器请通过文件选择器读取备份内容'));
