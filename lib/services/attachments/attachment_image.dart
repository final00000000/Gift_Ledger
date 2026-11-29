import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

const attachmentMaxBytes = 10 * 1024 * 1024;
const attachmentMaxPixels = 40 * 1000 * 1000;
const attachmentThumbnailExtent = 320;
const attachmentMaxPerRecord = 6;
const attachmentBackupMaxBytes = 20 * 1024 * 1024;

String attachmentMime(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > attachmentMaxBytes) {
    throw const FormatException('每张凭证需为不超过 10 MB 的图片');
  }
  if (bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71 &&
      bytes[4] == 13 &&
      bytes[5] == 10 &&
      bytes[6] == 26 &&
      bytes[7] == 10) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 255 &&
      bytes[1] == 216 &&
      bytes[2] == 255) {
    return 'image/jpeg';
  }
  if (bytes.length >= 12 &&
      String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
    return 'image/webp';
  }
  throw const FormatException('仅支持 JPEG、PNG 或 WebP 图片');
}

/// 编解码由引擎异步处理，限制解码尺寸，避免原图展开后占用巨量内存。
Future<Uint8List> createAttachmentThumbnail(Uint8List bytes) async {
  attachmentMime(bytes);
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  ui.Image? image;
  try {
    descriptor = await ui.ImageDescriptor.encoded(buffer);
    if (descriptor.width * descriptor.height > attachmentMaxPixels) {
      throw const FormatException('图片像素过大，请选择不超过 4000 万像素的图片');
    }
    final ratio = math.min(
        1.0,
        attachmentThumbnailExtent /
            math.max(descriptor.width, descriptor.height));
    codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (descriptor.width * ratio).round()),
      targetHeight: math.max(1, (descriptor.height * ratio).round()),
    );
    if (codec.frameCount != 1) {
      throw const FormatException('凭证需为静态图片，不支持动画图片');
    }
    image = (await codec.getNextFrame()).image;
    final encoded = await image.toByteData(format: ui.ImageByteFormat.png);
    if (encoded == null) throw const FormatException('无法生成图片预览');
    return encoded.buffer.asUint8List();
  } on FormatException {
    rethrow;
  } catch (_) {
    throw const FormatException('图片损坏或无法解码，请重新选择');
  } finally {
    image?.dispose();
    codec?.dispose();
    descriptor?.dispose();
    buffer.dispose();
  }
}
