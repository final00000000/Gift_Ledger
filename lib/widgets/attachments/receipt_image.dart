import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/attachments/attachment_store.dart';
import '../../services/security_service.dart';
import '../../theme/app_theme.dart';

/// 锁定时卸载图片子树，不解码或在读屏中保留私密图片说明。
class ReceiptImage extends StatefulWidget {
  const ReceiptImage(
      {super.key,
      required this.id,
      required this.store,
      this.original = false});

  final String id;
  final AttachmentStore store;
  final bool original;

  @override
  State<ReceiptImage> createState() => _ReceiptImageState();
}

class _ReceiptImageState extends State<ReceiptImage> {
  final _security = SecurityService();
  Future<Uint8List?>? _bytes;

  @override
  void initState() {
    super.initState();
    _security.isUnlocked.addListener(_privacyChanged);
    _setImage();
  }

  @override
  void didUpdateWidget(ReceiptImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.original != widget.original) {
      _setImage();
    }
  }

  void _setImage() {
    _bytes = _security.isUnlocked.value ? _loadImage() : null;
  }

  Future<Uint8List?> _loadImage() async {
    try {
      return await (widget.original
          ? widget.store.loadOriginal(widget.id)
          : widget.store.loadThumbnail(widget.id));
    } catch (_) {
      // 提前接住异常：解锁通知到下一帧挂载 FutureBuilder 之间也可能读取失败。
      return null;
    }
  }

  void _privacyChanged() {
    setState(_setImage);
  }

  @override
  void dispose() {
    _security.isUnlocked.removeListener(_privacyChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_security.isUnlocked.value) {
      return Center(
          child: Icon(Icons.visibility_off_outlined,
              semanticLabel: '凭证已隐藏',
              color: AppTheme.colors(context).textSecondary));
    }
    return FutureBuilder<Uint8List?>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            !snapshot.hasData) {
          return Center(
              child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.broken_image_outlined,
                  color: AppTheme.colors(context).textSecondary),
              const SizedBox(height: 8),
              Text('凭证无法读取\n请从备份恢复',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.colors(context).textSecondary)),
            ]),
          ));
        }
        if (!snapshot.hasData) {
          return const Center(
              child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2)));
        }
        return Image.memory(
          snapshot.data!,
          fit: widget.original ? BoxFit.contain : BoxFit.cover,
          cacheWidth: widget.original ? 2048 : 320,
          excludeFromSemantics: true,
          gaplessPlayback: false,
          errorBuilder: (_, __, ___) =>
              const Center(child: Icon(Icons.broken_image_outlined)),
        );
      },
    );
  }
}
