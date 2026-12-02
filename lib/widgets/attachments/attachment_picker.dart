import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/attachments/attachment_store.dart';
import '../app_selection.dart';
import 'gallery_picker_stub.dart'
    if (dart.library.io) 'gallery_picker_io.dart';

/// 先检查文件大小，再读取有界流，避免选择大文件时一次性分配全部内存。
Future<Uint8List?> pickReceiptImage(BuildContext context) async {
  final isMobile = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  final source = await showAppChoiceSheet<String>(
    context: context,
    title: '添加凭证',
    subtitle: '选择转账截图或礼金照片，每张不超过 10 MB',
    choices: [
      AppChoice(
        value: 'photos',
        label: Text(isMobile ? '从相册选择' : '选择图片'),
        subtitle: const Text('照片、截图和已保存的图片'),
        icon: Icons.photo_library_outlined,
      ),
      const AppChoice(
        value: 'files',
        label: Text('从文件选择'),
        subtitle: Text('JPEG、PNG 或 WebP 图片'),
        icon: Icons.folder_open_rounded,
      ),
    ],
  );
  if (source == null || !context.mounted) return null;

  if (source == 'photos' && supportsCustomGalleryPicker) {
    return pickReceiptImageFromGallery(context);
  }

  // 原生 iOS 等待退出动画；浏览器保持用户点击触发，避免拦截文件选择器。
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  if (!context.mounted) return null;
  return pickReceiptImageFromSource(fromPhotos: source == 'photos');
}

Future<Uint8List?> pickReceiptImageFromSource(
    {required bool fromPhotos}) async {
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(
      type: fromPhotos ? FileType.image : FileType.custom,
      allowedExtensions: fromPhotos ? null : ['jpg', 'jpeg', 'png', 'webp'],
      allowCompression: fromPhotos,
      compressionQuality: 90,
      withData: false,
      withReadStream: true,
      allowMultiple: false,
    );
  } on PlatformException catch (error) {
    if (error.code.toLowerCase().contains('denied') ||
        error.code.toLowerCase().contains('permission')) {
      throw const FormatException('无法读取图片，请在系统设置中检查照片或文件访问权限，也可从文件选择');
    }
    throw const FormatException('暂时无法打开图片选择器，请重试或从文件选择');
  }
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
    return _validateReceiptBytes(bytes.takeBytes());
  }
  if (file.bytes != null) return _validateReceiptBytes(file.bytes!);
  throw const FormatException('无法读取所选图片，请重新选择');
}

Uint8List _validateReceiptBytes(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > attachmentMaxBytes) {
    throw const FormatException('每张凭证需为不超过 10 MB 的图片');
  }
  return bytes;
}
