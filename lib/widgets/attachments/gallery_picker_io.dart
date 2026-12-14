import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

import '../../services/attachments/attachment_store.dart';
import 'gallery_theme_delegate.dart';

bool get supportsCustomGalleryPicker =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// 移动端使用纯 Flutter 渲染的精美相册（wechat_assets_picker），
/// 缩略图分级加载并先校验文件大小，保证滚动丝滑与内存安全。
Future<Uint8List?> pickReceiptImageFromGallery(BuildContext context) async {
  List<AssetEntity>? assets;
  try {
    assets = await _openReceiptGallery(context);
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

Future<List<AssetEntity>?> _openReceiptGallery(BuildContext context) async {
  const permission = PermissionRequestOption(
    androidPermission:
        AndroidPermission(type: RequestType.image, mediaLocation: false),
  );
  final granted = await AssetPicker.permissionCheck(requestOption: permission);
  if (!context.mounted) return null;
  final navigator = Navigator.of(context, rootNavigator: true);
  late final Widget picker;
  final route = AssetPickerPageRoute<List<AssetEntity>>(builder: (_) => picker);
  final provider = DefaultAssetPickerProvider(
    maxAssets: 1,
    pageSize: 60,
    requestType: RequestType.image,
    initializeDelayDuration: route.transitionDuration,
  );
  picker = buildReceiptGalleryPicker(
    permission: permission,
    delegate: ReceiptGalleryPickerDelegate(
      provider: provider,
      initialPermission: granted,
      initialTheme: Theme.of(context),
      locale: Localizations.maybeLocaleOf(context),
    ),
  );
  return navigator.push(route);
}
