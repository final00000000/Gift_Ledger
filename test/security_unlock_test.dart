import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/utils/security_unlock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('页面在异步安全检查期间关闭时，不再弹出 PIN 验证框', () async {
    final security = SecurityService.forTesting(
        _MemorySecurityStorage({'sec_mode': SecurityService.modeFortress}));
    addTearDown(security.dispose);
    await security.init();

    final context = _TestBuildContext();
    final unlockFuture = security.ensureUnlocked(context);
    context.unmount();

    expect(await unlockFuture, isFalse);
  });

  test('安全存储初始化失败后可重试并成功', () async {
    final storage = _FailOnceSecurityStorage();
    final security = SecurityService.forTesting(storage);
    addTearDown(security.dispose);

    await expectLater(security.init(), throwsStateError);
    expect(security.isUnlocked.value, isFalse);

    await security.init();
    expect(await security.getSecurityMode(), SecurityService.modeFortress);
    expect(security.isUnlocked.value, isFalse);
    await security.init();
    expect(storage.modeReadCount, 2);
  });

  test('安全存储不可用时解锁入口失败关闭，随后仍可重试', () async {
    final storage = _FailOnceSecurityStorage();
    final security = SecurityService.forTesting(storage);
    addTearDown(security.dispose);
    final context = _TestBuildContext();

    expect(await security.ensureUnlocked(context), isFalse);
    expect(security.isUnlocked.value, isFalse);

    context.unmount();
    expect(await security.ensureUnlocked(context), isFalse);
    expect(storage.modeReadCount, 2);
  });
}

class _FailOnceSecurityStorage implements SecurityStorage {
  bool _shouldFail = true;
  int modeReadCount = 0;

  @override
  Future<String?> read({required String key}) async {
    if (key == 'sec_mode') {
      modeReadCount++;
      if (_shouldFail) {
        _shouldFail = false;
        throw StateError('temporary secure-storage failure');
      }
      return SecurityService.modeFortress;
    }
    return null;
  }

  @override
  Future<void> write({required String key, required String? value}) async {}

  @override
  Future<void> delete({required String key}) async {}
}

class _MemorySecurityStorage implements SecurityStorage {
  _MemorySecurityStorage(this.values);

  final Map<String, String> values;

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

class _TestBuildContext implements BuildContext {
  bool _mounted = true;

  void unmount() => _mounted = false;

  @override
  bool get mounted => _mounted;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
