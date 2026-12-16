import 'package:flutter/material.dart';

/// 界面语义色。品牌插画使用固定配色，文字、背景和控件随主题变化。
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.textPrimary,
    required this.textSecondary,
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.accent,
    required this.success,
    required this.warning,
    required this.error,
    required this.shadow,
    required this.glassBackground,
    required this.glassBorder,
  });

  final Color primary;
  final Color textPrimary;
  final Color textSecondary;
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color border;
  final Color accent;
  final Color success;
  final Color warning;
  final Color error;
  final Color shadow;
  final Color glassBackground;
  final Color glassBorder;

  static const light = AppColors(
    primary: Color(0xFFC62828),
    textPrimary: Color(0xFF2D2D2D),
    textSecondary: Color(0xFF6B6B6B),
    background: Color(0xFFFAF8F5),
    surface: Color(0xFFFFFFFF),
    surfaceVariant: Color(0xFFF3EEE7),
    border: Color(0xFFE2DAD2),
    accent: Color(0xFF8F5E00),
    success: Color(0xFF2E6B38),
    warning: Color(0xFF8C5900),
    error: Color(0xFFBA1A1A),
    shadow: Color(0x18000000),
    glassBackground: Color(0xEBFFFFFF),
    glassBorder: Color(0xFFE2DAD2),
  );

  // 暗色采用墨色底、朱砂红与鎏金点缀，避免 Material 3 种子色生成的粉调。
  static const dark = AppColors(
    primary: Color(0xFFE8675C),
    textPrimary: Color(0xFFF2EAE2),
    textSecondary: Color(0xFFC7B9AD),
    background: Color(0xFF161210),
    surface: Color(0xFF201B18),
    surfaceVariant: Color(0xFF2B2420),
    border: Color(0xFF4A3D35),
    accent: Color(0xFFDDB966),
    success: Color(0xFF93CEA0),
    warning: Color(0xFFEAC178),
    error: Color(0xFFFF948A),
    shadow: Color(0x66000000),
    glassBackground: Color(0xEB201B18),
    glassBorder: Color(0xFF4A3D35),
  );

  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? primary,
    Color? textPrimary,
    Color? textSecondary,
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? border,
    Color? accent,
    Color? success,
    Color? warning,
    Color? error,
    Color? shadow,
    Color? glassBackground,
    Color? glassBorder,
  }) =>
      AppColors(
        primary: primary ?? this.primary,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceVariant: surfaceVariant ?? this.surfaceVariant,
        border: border ?? this.border,
        accent: accent ?? this.accent,
        success: success ?? this.success,
        warning: warning ?? this.warning,
        error: error ?? this.error,
        shadow: shadow ?? this.shadow,
        glassBackground: glassBackground ?? this.glassBackground,
        glassBorder: glassBorder ?? this.glassBorder,
      );

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      primary: Color.lerp(primary, other.primary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      glassBackground: Color.lerp(glassBackground, other.glassBackground, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
    );
  }
}
