import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/update/update_keys.dart';
import 'package:gift_ledger/services/update/update_repository.dart';
import 'package:gift_ledger/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
// 仅测试插件持久化失败，不增加应用运行时依赖。
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('缺省和未知配置回退跟随系统，已知配置正常恢复', () {
    for (final value in [null, '', 'invalid', 'DARK']) {
      expect(ThemeController.parseMode(value), ThemeMode.system);
    }
    for (final mode in ThemeMode.values) {
      expect(ThemeController.parseMode(mode.name), mode);
    }
    final controller = ThemeController(persist: (_) async => true);
    addTearDown(controller.dispose);
    expect(controller.mode, ThemeMode.system);
  });

  test('三种模式落盘后可由新控制器恢复', () async {
    SharedPreferences.setMockInitialValues({});
    final config = ConfigService();
    await config.init();
    await config.remove(ThemeController.preferenceKey);
    final controller = ThemeController.fromConfig(config);
    addTearDown(controller.dispose);
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await controller.setMode(mode);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(ThemeController.preferenceKey), mode.name);
      final restored = ThemeController.fromConfig(config);
      expect(restored.mode, mode);
      restored.dispose();
    }
    await config.setString(ThemeController.preferenceKey, 'bad-value');
    final invalid = ThemeController.fromConfig(config);
    expect(invalid.mode, ThemeMode.system);
    invalid.dispose();
  });

  test('保存中即时更新外观且不重复写入，失败恢复旧模式', () async {
    final pending = Completer<bool>();
    var writes = 0;
    final controller = ThemeController(persist: (_) {
      writes++;
      return pending.future;
    });
    addTearDown(controller.dispose);
    final save = controller.setMode(ThemeMode.dark);
    final failure = expectLater(save, throwsStateError);
    expect(controller.mode, ThemeMode.dark);
    expect(controller.isSaving, isTrue);
    await controller.setMode(ThemeMode.light);
    expect(writes, 1);
    pending.complete(false);
    await failure;
    expect(controller.mode, ThemeMode.system);
    expect(controller.isSaving, isFalse);
  });

  for (final throwsError in [false, true]) {
    test('真实配置写入${throwsError ? '抛异常' : '返回false'}后重新读取仍为旧选择', () async {
      SharedPreferences.setMockInitialValues({});
      final config = ConfigService();
      await config.init();
      await config.setString(ThemeController.preferenceKey, 'light');
      final originalStore = SharedPreferencesStorePlatform.instance;
      addTearDown(
          () => SharedPreferencesStorePlatform.instance = originalStore);
      SharedPreferencesStorePlatform.instance =
          _FailingPreferences(throwsError);
      final controller = ThemeController.fromConfig(config);
      addTearDown(controller.dispose);
      await expectLater(controller.setMode(ThemeMode.dark), throwsStateError);
      expect(controller.mode, ThemeMode.light);
      expect(config.getString(ThemeController.preferenceKey), 'light');
      final recreated = ThemeController.fromConfig(config);
      expect(recreated.mode, ThemeMode.light);
      recreated.dispose();
    });

    test('配置事务写入${throwsError ? '抛异常' : '返回false'}不使有效更新降级到旧缓存', () async {
      SharedPreferences.setMockInitialValues({});
      final config = ConfigService();
      await config.init();
      final oldManifest = jsonEncode(_manifest('1.3.0'));
      await config.setString(updateManifestCacheKey, oldManifest);
      final originalStore = SharedPreferencesStorePlatform.instance;
      addTearDown(
          () => SharedPreferencesStorePlatform.instance = originalStore);
      SharedPreferencesStorePlatform.instance =
          _FailingPreferences(throwsError);
      var requests = 0;
      final repository = UpdateRepository(
        configService: config,
        fetcher: (_, __) async {
          requests++;
          return jsonEncode(_manifest('1.4.0'));
        },
      );
      final manifest = await repository.fetchManifest();
      expect(manifest.stable.android!.version, '1.4.0');
      expect(config.getString(updateManifestCacheKey), oldManifest);
      expect(requests, 1, reason: '缓存失败不能被误认为下载失败并触发备用源');
    });
  }

  test('保存抛异常时回滚并通知，销毁后异步完成不通知已销毁监听器', () async {
    final controller = ThemeController(persist: (_) async {
      throw StateError('磁盘不可写');
    });
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);
    await expectLater(controller.setMode(ThemeMode.dark), throwsStateError);
    expect(controller.mode, ThemeMode.system);
    expect(notifications, 2);

    final pending = Completer<bool>();
    final disposed = ThemeController(persist: (_) => pending.future);
    final write = disposed.setMode(ThemeMode.dark);
    disposed.dispose();
    pending.complete(true);
    await expectLater(write, completes);
  });
}

Map<String, Object> _manifest(String version) => {
      'schemaVersion': 1,
      'generatedAt': '2026-11-29T00:00:00Z',
      'channels': {
        'stable': {
          'android': {
            'version': version,
            'buildNumber': 1040099,
            'downloadUrl': 'https://example.invalid/app.apk',
            'sha256': 'a' * 64,
            'packageType': 'apk',
            'notes': '配置持久化兼容回归',
          },
        },
        'beta': <String, Object>{},
      },
    };

class _FailingPreferences extends InMemorySharedPreferencesStore {
  _FailingPreferences(this.throwsError) : super.empty();
  final bool throwsError;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (throwsError) throw StateError('模拟偏好存储不可写');
    return false;
  }
}
