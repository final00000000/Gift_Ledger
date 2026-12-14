import 'dart:js_interop';

@JS('giftLedgerAppearance.sync')
external void _syncAppearance(JSString mode, JSBoolean dark);

/// 同步浏览器工具栏及下次启动的首帧背景。
void syncPlatformAppearance(String mode, bool dark) {
  _syncAppearance(mode.toJS, dark.toJS);
}
