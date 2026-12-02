import 'package:flutter/material.dart';

import 'config_service.dart';

class ThemePreference extends ChangeNotifier {
  ThemePreference(this._config);

  final ConfigService _config;
  static const _key = 'theme_mode';

  ThemeMode get mode => switch (_config.getString(_key)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> select(ThemeMode newMode) async {
    if (newMode == mode) return;
    // ConfigService updates its in-memory value before the platform write.
    final saved = _config.setString(_key, newMode.name);
    notifyListeners();
    await saved;
  }
}

extension ThemeModeLabel on ThemeMode {
  String get label => switch (this) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };
}
