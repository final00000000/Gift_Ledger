import 'package:flutter/material.dart';

import '../services/config_service.dart';

/// 只保存用户选择；系统亮度由 MaterialApp 解析，避免全局可变调色板。
class ThemeController extends ChangeNotifier {
  ThemeController({
    ThemeMode initialMode = ThemeMode.system,
    required Future<bool> Function(String value) persist,
  })  : _mode = initialMode,
        _persist = persist;

  factory ThemeController.fromConfig(ConfigService config) {
    return ThemeController(
      initialMode: parseMode(config.getString(preferenceKey)),
      persist: (value) => config.setString(preferenceKey, value),
    );
  }

  static const preferenceKey = 'theme_mode';
  final Future<bool> Function(String value) _persist;
  ThemeMode _mode;
  bool _saving = false;
  bool _disposed = false;

  ThemeMode get mode => _mode;
  bool get isSaving => _saving;

  static ThemeMode parseMode(String? value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  Future<void> setMode(ThemeMode mode) async {
    if (_saving || mode == _mode) return;
    final previous = _mode;
    _mode = mode;
    _saving = true;
    notifyListeners();
    try {
      if (!await _persist(mode.name)) {
        throw StateError('主题设置保存失败');
      }
    } catch (_) {
      _mode = previous;
      rethrow;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
