import 'dart:typed_data';

import 'package:flutter/material.dart';

/// 非移动/Web 平台不支持自定义相册插件，返回 null 由调用方回退到文件选择器。
bool get supportsCustomGalleryPicker => false;

Future<Uint8List?> pickReceiptImageFromGallery(BuildContext context) async =>
    null;
