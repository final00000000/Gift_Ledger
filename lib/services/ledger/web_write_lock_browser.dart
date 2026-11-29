import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:web/web.dart' as web;

/// 同源标签页和worker共用浏览器锁；不支持时拒绝写入，避免静默覆盖。
Future<T> withLedgerWriteLock<T>(Future<T> Function() action) async {
  if (!web.window.isSecureContext ||
      !web.window.navigator.hasProperty('locks'.toJS).toDart) {
    throw StateError('此浏览器不支持安全的多窗口写入，请使用 HTTPS 或本地客户端');
  }
  late T result;
  Object? failure;
  StackTrace? failureStack;
  final callback = ((JSAny? _) {
    return (() async {
      try {
        result = await action();
      } catch (error, stack) {
        // 避免转换成JS Promise拒绝时丢失可供界面展示的Dart错误信息。
        failure = error;
        failureStack = stack;
      }
      return null;
    })()
        .toJS;
  }).toJS;
  await web.window.navigator.locks
      .request('gift-ledger-v5-write', callback)
      .toDart;
  if (failure != null) {
    Error.throwWithStackTrace(failure!, failureStack!);
  }
  return result;
}
