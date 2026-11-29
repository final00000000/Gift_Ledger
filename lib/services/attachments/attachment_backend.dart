import 'dart:typed_data';

/// 只接收服务生成的内容地址；平台实现不得接受外部文件路径。
abstract class AttachmentBackend {
  Future<Uint8List?> read(String id, {bool thumbnail = false});

  /// 将已校验的完整 blob 原子写入或替换，不能原地截断旧文件。
  Future<void> write(String id, Uint8List bytes, {bool thumbnail = false});
}

void validateAttachmentId(String id) {
  if (!RegExp(r'^a_[0-9a-f]{64}$').hasMatch(id)) {
    throw const FormatException('凭证标识无效');
  }
}
