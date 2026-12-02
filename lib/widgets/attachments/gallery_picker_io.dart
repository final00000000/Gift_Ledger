import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../../services/attachments/attachment_store.dart';
import '../../theme/app_theme.dart';

bool get supportsCustomGalleryPicker =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

ThemeData _buildGalleryTheme(BuildContext context) {
  final theme = Theme.of(context);
  final colors = context.ledgerColors;
  final base = AssetPicker.themeData(colors.red,
      light: theme.brightness == Brightness.light);
  return base.copyWith(
    scaffoldBackgroundColor: colors.paper,
    canvasColor: colors.surface,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: colors.paper,
      foregroundColor: colors.ink,
      systemOverlayStyle: AppTheme.systemBars(theme.brightness),
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    bottomAppBarTheme: base.bottomAppBarTheme.copyWith(
      color: colors.surface,
      elevation: 0,
    ),
    colorScheme: base.colorScheme.copyWith(
      primary: colors.red,
      secondary: colors.red,
      onPrimary: colors.onRed,
      onSecondary: colors.onRed,
      onSurface: colors.ink,
      surface: colors.paper,
    ),
  );
}

/// 移动端使用纯 Flutter 渲染的精美相册（wechat_assets_picker），
/// 缩略图分级加载并先校验文件大小，保证滚动丝滑与内存安全。
Future<Uint8List?> pickReceiptImageFromGallery(BuildContext context) async {
  List<AssetEntity>? assets;
  try {
    assets = await AssetPicker.pickAssets(
      context,
      pickerConfig: AssetPickerConfig(
        maxAssets: 1,
        requestType: RequestType.image,
        gridCount: 3,
        pageSize: 60,
        gridThumbnailSize: const ThumbnailSize.square(260),
        previewThumbnailSize: const ThumbnailSize(1280, 1280),
        pickerTheme: _buildGalleryTheme(context),
        textDelegate: const AssetPickerTextDelegate(),
        enableLivePhoto: false,
      ),
    );
  } on StateError {
    throw const FormatException('无法访问相册，请在系统设置中开启照片权限，也可改用“从文件选择”');
  } on PlatformException catch (error) {
    if (error.code.toLowerCase().contains('denied') ||
        error.code.toLowerCase().contains('permission')) {
      throw const FormatException('无法访问相册，请在系统设置中开启照片权限，也可改用“从文件选择”');
    }
    throw const FormatException('暂时无法打开相册，请重试或改用“从文件选择”');
  }

  if (assets == null || assets.isEmpty) return null;
  final asset = assets.first;
  final file = await asset.file;
  if (file != null) {
    final length = await file.length();
    if (length <= 0 || length > attachmentMaxBytes) {
      throw const FormatException('图片超过 10 MB，请选择较小的图片');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.length > attachmentMaxBytes) {
      throw const FormatException('每张凭证需为不超过 10 MB 的图片');
    }
    return bytes;
  }

  final bytes = await asset.originBytes;
  if (bytes == null || bytes.isEmpty) {
    throw const FormatException('无法读取所选图片，请重新选择');
  }
  if (bytes.length > attachmentMaxBytes) {
    throw const FormatException('图片超过 10 MB，请选择较小的图片');
  }
  return bytes;
}
