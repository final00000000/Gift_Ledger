import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'attachment_backend.dart';
import 'attachment_backend_io.dart'
    if (dart.library.js_interop) 'attachment_backend_web.dart';
import 'attachment_image.dart';

export 'attachment_backend.dart';
export 'attachment_image.dart'
    show attachmentMaxPerRecord, attachmentMaxBytes, attachmentBackupMaxBytes;

class AttachmentStore {
  AttachmentStore({AttachmentBackend? backend})
      : _backend = backend ?? createAttachmentBackend();

  final AttachmentBackend _backend;

  Future<String> addImage(Uint8List bytes) async {
    final thumbnail = await createAttachmentThumbnail(bytes);
    final id = 'a_${await compute(_imageDigest, bytes)}';
    await _write(id, bytes, thumbnail);
    return id;
  }

  Future<Uint8List> loadOriginal(String id) async {
    validateAttachmentId(id);
    final bytes = await _backend.read(id);
    if (bytes == null) throw const FormatException('凭证文件缺失，请从完整备份恢复');
    if ('a_${await compute(_imageDigest, bytes)}' != id) {
      throw const FormatException('凭证校验失败，请从完整备份恢复');
    }
    return bytes;
  }

  Future<Uint8List> loadThumbnail(String id) async {
    validateAttachmentId(id);
    final thumbnail = await _backend.read(id, thumbnail: true);
    if (thumbnail != null) return thumbnail;
    final bytes = await loadOriginal(id);
    final generated = await createAttachmentThumbnail(bytes);
    await _backend.write(id, generated, thumbnail: true);
    return generated;
  }

  Future<Map<String, dynamic>> exportEntries(Iterable<String> ids) async {
    final result = <String, dynamic>{};
    var total = 0;
    for (final id in ids.toSet()) {
      final bytes = await loadOriginal(id);
      total += bytes.length;
      _checkTotal(total);
      result[id] = {
        'mimeType': attachmentMime(bytes),
        'bytesBase64': base64Encode(bytes),
        'sha256': id.substring(2),
      };
    }
    return result;
  }

  /// 只读检查引用的原始凭证；备份恢复可据此修复同元数据下的缺图或坏图。
  Future<Set<String>> missingOrDamagedIds(Iterable<String> ids) async {
    final missing = <String>{};
    for (final id in ids.toSet()) {
      try {
        final bytes = await loadOriginal(id);
        await createAttachmentThumbnail(bytes);
        final thumbnail = await _backend.read(id, thumbnail: true);
        if (thumbnail != null) await createAttachmentThumbnail(thumbnail);
      } catch (_) {
        missing.add(id);
      }
    }
    return missing;
  }

  Future<void> validateEntries(Map<String, dynamic> entries) async {
    var total = 0;
    for (final entry in entries.entries) {
      final bytes = await _decodeEntry(entry.key, entry.value);
      total += bytes.length;
      _checkTotal(total);
      await createAttachmentThumbnail(bytes);
    }
  }

  Future<AttachmentImportStage> stageImportEntries(
      Map<String, dynamic> entries) async {
    // 完整预检通过后才写任何 blob；图片逐张处理，不同时展开全部像素。
    await validateEntries(entries);
    for (final entry in entries.entries) {
      final bytes = await _decodeEntry(entry.key, entry.value);
      await _write(entry.key, bytes, await createAttachmentThumbnail(bytes));
    }
    return AttachmentImportStage._();
  }

  Future<void> _write(String id, Uint8List bytes, Uint8List thumbnail) async {
    // 校验入站内容，而不是因为本地损坏就拒绝可信备份修复。
    if ('a_${await compute(_imageDigest, bytes)}' != id) {
      throw const FormatException('凭证内容与标识不匹配，已停止保存');
    }
    Uint8List? existing;
    try {
      existing = await _backend.read(id);
    } catch (_) {
      // 浏览器中的坏 base64 与原图缺失均可被完整可信 blob 替换。
      existing = null;
    }
    if (existing == null ||
        'a_${await compute(_imageDigest, existing)}' != id) {
      await _backend.write(id, bytes);
    }
    // 缩略图是可重建派生数据，完整恢复时刷新它以修复旧的损坏预览。
    await _backend.write(id, thumbnail, thumbnail: true);
  }

  Future<Uint8List> _decodeEntry(String id, dynamic raw) async {
    validateAttachmentId(id);
    if (raw is! Map ||
        raw['bytesBase64'] is! String ||
        raw['sha256'] is! String) {
      throw const FormatException('凭证备份格式不完整');
    }
    final encoded = raw['bytesBase64'] as String;
    if (encoded.length > ((attachmentMaxBytes + 2) ~/ 3) * 4) {
      throw const FormatException('备份中的凭证超过 10 MB');
    }
    final bytes = base64Decode(encoded);
    final hash = await compute(_imageDigest, bytes);
    if (id != 'a_$hash' ||
        raw['sha256'] != hash ||
        raw['mimeType'] != attachmentMime(bytes)) {
      throw const FormatException('凭证内容、类型或校验值不匹配');
    }
    return bytes;
  }

  void _checkTotal(int bytes) {
    if (bytes > attachmentBackupMaxBytes) {
      throw const FormatException('本次完整备份的凭证总量不能超过 20 MB');
    }
  }
}

String _imageDigest(Uint8List bytes) => sha256.convert(bytes).toString();

/// Blob 不可变且可被多个记录引用。失败时仅撤销提交意图，不冒险删除共享文件。
/// 未引用 blob 可保留在私有目录；不会改变任何账本记录或覆盖已有凭证。
class AttachmentImportStage {
  AttachmentImportStage._();
  bool _finished = false;

  Future<void> commit() async {
    _finished = true;
  }

  Future<void> rollback() async {
    if (!_finished) _finished = true;
  }
}
