import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'attachment_backend.dart';

AttachmentBackend createAttachmentBackend() => _WebAttachmentBackend();

class _WebAttachmentBackend implements AttachmentBackend {
  String _key(String id, bool thumbnail) {
    validateAttachmentId(id);
    return 'gift_receipt_${thumbnail ? 'thumb_' : ''}$id';
  }

  @override
  Future<Uint8List?> read(String id, {bool thumbnail = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_key(id, thumbnail));
    return encoded == null ? null : base64Decode(encoded);
  }

  @override
  Future<void> write(String id, Uint8List bytes,
      {bool thumbnail = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _key(id, thumbnail);
    try {
      if (!await prefs.setString(key, base64Encode(bytes))) {
        throw const FormatException('浏览器存储空间不足，凭证未保存');
      }
    } catch (_) {
      throw const FormatException('浏览器无法保存凭证，请检查剩余存储空间');
    }
  }
}
