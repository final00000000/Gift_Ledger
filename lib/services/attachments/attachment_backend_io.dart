import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'attachment_backend.dart';

AttachmentBackend createAttachmentBackend() => _FileAttachmentBackend();

class _FileAttachmentBackend implements AttachmentBackend {
  Future<Directory>? _directory;

  Future<Directory> _root() => _directory ??= _createRoot();

  Future<Directory> _createRoot() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/gift_ledger/receipts')
        .create(recursive: true);
  }

  Future<File> _file(String id, bool thumbnail) async {
    validateAttachmentId(id);
    final root = await _root();
    return File('${root.path}/$id${thumbnail ? '.thumb.png' : '.image'}');
  }

  @override
  Future<Uint8List?> read(String id, {bool thumbnail = false}) async {
    final file = await _file(id, thumbnail);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String id, Uint8List bytes,
      {bool thumbnail = false}) async {
    final target = await _file(id, thumbnail);
    final nonce = Random.secure().nextInt(1 << 32);
    final temporary = File('${target.path}.$nonce.tmp');
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      // 服务已验证原图哈希。完整写完后同目录替换，可修复损坏文件，
      // 绝不先删除或截断旧目标；失败时旧文件仍可用于恢复诊断。
      await temporary.rename(target.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }
}
