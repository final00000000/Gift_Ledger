import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'platform_appearance_stub.dart'
    if (dart.library.js_interop) 'platform_appearance_web.dart';
import 'theme_data.dart';

/// 同步系统栏和原生窗口；跟随系统时仍保留 system 语义。
class ThemeSystemUi extends StatefulWidget {
  const ThemeSystemUi({super.key, required this.mode, required this.child});

  final ThemeMode mode;
  final Widget child;

  @override
  State<ThemeSystemUi> createState() => _ThemeSystemUiState();
}

class _ThemeSystemUiState extends State<ThemeSystemUi> {
  static const _channel = MethodChannel('gift_ledger/appearance');
  ({ThemeMode mode, Brightness brightness})? _lastAppearance;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final appearance = (mode: widget.mode, brightness: brightness);
    if (_lastAppearance != appearance) {
      _lastAppearance = appearance;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _lastAppearance == appearance) {
          unawaited(_syncNativeAppearance(appearance));
        }
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: themeOverlayStyle(brightness),
      child: widget.child,
    );
  }

  Future<void> _syncNativeAppearance(
    ({ThemeMode mode, Brightness brightness}) appearance,
  ) async {
    syncPlatformAppearance(
      appearance.mode.name,
      appearance.brightness == Brightness.dark,
    );
    // 系统栏由 AnnotatedRegion 按当前路由背景决定，不能在帧后覆盖页面样式。
    try {
      await _channel.invokeMethod<void>('setThemeMode', {
        'mode': appearance.mode.name,
        'dark': appearance.brightness == Brightness.dark,
      });
    } on MissingPluginException {
      // Web 和 widget 测试没有原生窗口。
    } on PlatformException catch (error) {
      debugPrint('无法同步原生窗口主题: ${error.code}');
    }
  }
}
