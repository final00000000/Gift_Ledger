import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../services/attachments/attachment_store.dart';

/// 先检查文件大小，再读取有界流，避免选择大文件时一次性分配全部内存。
Future<Uint8List?> pickReceiptImage() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    withData: false,
    withReadStream: true,
    allowMultiple: false,
  );
  if (result == null) return null;
  final file = result.files.single;
  if (file.size <= 0 || file.size > attachmentMaxBytes) {
    throw const FormatException('每张凭证需为不超过 10 MB 的图片');
  }
  if (file.readStream != null) {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.readStream!) {
      if (bytes.length + chunk.length > attachmentMaxBytes) {
        throw const FormatException('图片超过 10 MB，请选择较小的图片');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
  if (file.bytes != null) return file.bytes;
  throw const FormatException('无法读取所选图片，请重新选择');
}
