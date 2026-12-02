import 'package:flutter/material.dart';

/// iPad 分享面板要求一个位于当前窗口内的非空锚点。
Rect shareOriginFor(BuildContext context) {
  final viewport = Offset.zero & MediaQuery.sizeOf(context);
  final renderObject = context.findRenderObject();
  if (renderObject is RenderBox && renderObject.hasSize) {
    final rect = (renderObject.localToGlobal(Offset.zero) & renderObject.size)
        .intersect(viewport);
    if (rect.width > 0 && rect.height > 0) return rect;
  }
  return Rect.fromCenter(center: viewport.center, width: 1, height: 1);
}
