import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/utils/security_unlock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'sec_mode': SecurityService.modeFortress,
    });
    SecurityService().lock();
  });

  tearDown(() => SecurityService().dispose());

  test('页面在异步安全检查期间关闭时，不再弹出 PIN 验证框', () async {
    final security = SecurityService();
    await security.init();

    final context = _TestBuildContext();
    final unlockFuture = security.ensureUnlocked(context);
    context.unmount();

    expect(await unlockFuture, isFalse);
  });
}

class _TestBuildContext implements BuildContext {
  bool _mounted = true;

  void unmount() => _mounted = false;

  @override
  bool get mounted => _mounted;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
