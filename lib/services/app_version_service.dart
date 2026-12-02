import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 版本展示适用于所有平台，与是否支持应用内安装更新无关。
class AppVersionService {
  const AppVersionService();

  Future<String> getAppVersion() async {
    try {
      final version = (await PackageInfo.fromPlatform()).version.trim();
      if (version.isNotEmpty && !version.contains(r'$(')) return version;
    } on Exception {
      // 原生元数据不可用时读取随应用打包的版本。
    }
    final manifest = await rootBundle.loadString('pubspec.yaml');
    final match =
        RegExp(r'^version:\s*([^\s+#]+)', multiLine: true).firstMatch(manifest);
    if (match == null) throw const FormatException('无法读取应用版本');
    return match.group(1)!;
  }
}
