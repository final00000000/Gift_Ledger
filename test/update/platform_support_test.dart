import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/app_version_service.dart';
import 'package:gift_ledger/services/config_service.dart';
import 'package:gift_ledger/services/update/app_build_info_service.dart';
import 'package:gift_ledger/services/update/update_controller.dart';
import 'package:gift_ledger/services/update/update_prompt_policy.dart';
import 'package:gift_ledger/services/update/update_repository.dart';
import 'package:gift_ledger/models/update_manifest.dart';
import 'package:gift_ledger/widgets/update/update_channel_section.dart';
import 'package:gift_ledger/widgets/update/update_settings_section.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'update_test_helpers.dart';

class _NoNetworkRepository implements UpdateRepository {
  int calls = 0;
  @override
  String? get cachedManifestJson => null;
  @override
  Future<UpdateManifest> fetchManifest() async {
    calls++;
    throw StateError('不支持的平台不应请求更新');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ConfigService().init();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  for (final platform in TargetPlatform.values) {
    testWidgets('$platform 版本可读，关于页按平台显示更新入口', (tester) async {
      PackageInfo.setMockInitialValues(
          appName: '随礼记',
          packageName: 'test.app',
          version: '1.4.2',
          buildNumber: '1040299',
          buildSignature: '');
      expect(await const AppVersionService().getAppVersion(), '1.4.2');
      final supports = !kIsWeb &&
          (platform == TargetPlatform.android ||
              platform == TargetPlatform.windows);
      expect(AppBuildInfoService.supportsInAppUpdates, supports);
      final controller = FakeUpdateController.idle();
      await tester.pumpWidget(buildAboutTestApp(
          updateController: controller, currentVersion: '1.4.2'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('当前版本 v1.4.2'), findsWidgets);
      expect(find.byType(UpdateSettingsSection),
          supports ? findsOneWidget : findsNothing);
      expect(find.byType(UpdateChannelSection),
          supports ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    }, variant: TargetPlatformVariant({platform}));
  }

  test('不支持的平台直接返回 unsupported，不误报网络错误', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final repository = _NoNetworkRepository();
    final controller = UpdateController(
        repository: repository,
        appBuildInfoService: const AppBuildInfoService());
    await controller.checkForUpdates(source: UpdateCheckSource.manual);
    expect(controller.state.status, UpdateStateStatus.unsupported);
    expect(repository.calls, 0);
    controller.dispose();
  });
}
