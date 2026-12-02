import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/update/app_build_info_service.dart';
import 'package:gift_ledger/services/app_version_service.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('iOS 自签包可读取版本，应用内更新仍不启用', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    PackageInfo.setMockInitialValues(
        appName: '随礼记',
        packageName: 'self.signed',
        version: '1.4.2',
        buildNumber: '1040299',
        buildSignature: '');
    expect(await const AppVersionService().getAppVersion(), '1.4.2');
    await expectLater(const AppBuildInfoService().getCurrentBuildInfo(),
        throwsUnsupportedError);
  });

  test('原生版本为空时从打包配置读取', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    PackageInfo.setMockInitialValues(
        appName: '随礼记',
        packageName: 'self.signed',
        version: '',
        buildNumber: '',
        buildSignature: '');
    expect(await const AppVersionService().getAppVersion(),
        matches(RegExp(r'^\d+\.\d+\.\d+')));
  });
}
