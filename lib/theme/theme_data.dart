import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

SystemUiOverlayStyle themeOverlayStyle(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = dark ? AppColors.dark : AppColors.light;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: brightness,
    systemNavigationBarColor: colors.background,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}

ThemeData buildAppTheme(Brightness brightness) {
  final colors =
      brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme = _colorScheme(brightness, colors);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return _surfaceThemes(_controlThemes(base, colors), colors).copyWith(
    extensions: [colors],
    scaffoldBackgroundColor: colors.background,
    canvasColor: colors.surface,
    cardColor: colors.surface,
    dividerColor: colors.border,
    disabledColor: colors.textSecondary.withValues(alpha: 0.5),
    textTheme: _textTheme(base.textTheme, colors),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.background,
      foregroundColor: colors.textPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      systemOverlayStyle: themeOverlayStyle(brightness),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.textPrimary,
      ),
    ),
    iconTheme: IconThemeData(color: colors.primary),
  );
}

ColorScheme _colorScheme(Brightness brightness, AppColors colors) {
  if (brightness == Brightness.dark) {
    // 显式定义暗色配色，避免 fromSeed 生成 Material 3 粉调主色与容器色。
    return ColorScheme(
      brightness: Brightness.dark,
      primary: colors.primary,
      onPrimary: const Color(0xFF2B0805),
      primaryContainer: const Color(0xFF5C211C),
      onPrimaryContainer: const Color(0xFFFFDAD5),
      secondary: colors.accent,
      onSecondary: const Color(0xFF2E2200),
      secondaryContainer: const Color(0xFF453617),
      onSecondaryContainer: const Color(0xFFF5E0A8),
      tertiary: const Color(0xFFD6B36A),
      onTertiary: const Color(0xFF2E2200),
      tertiaryContainer: const Color(0xFF453617),
      onTertiaryContainer: const Color(0xFFF5E0A8),
      error: colors.error,
      onError: const Color(0xFF3B0505),
      errorContainer: const Color(0xFF5C1F1A),
      onErrorContainer: const Color(0xFFFFDAD5),
      surface: colors.surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceDim: colors.background,
      surfaceBright: colors.surfaceVariant,
      surfaceContainerLowest: colors.background,
      surfaceContainerLow: colors.surface,
      surfaceContainer: colors.surfaceVariant,
      surfaceContainerHigh: colors.surfaceVariant,
      surfaceContainerHighest: colors.surfaceVariant,
      outline: colors.border,
      outlineVariant: colors.border,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: const Color(0xFFE8DED5),
      onInverseSurface: const Color(0xFF2B2420),
      inversePrimary: const Color(0xFFA63D35),
      surfaceTint: Colors.transparent,
    );
  }
  return ColorScheme.fromSeed(
    seedColor: const Color(0xFFC62828),
    brightness: brightness,
    primary: colors.primary,
    onPrimary: Colors.white,
    secondary: colors.accent,
    onSecondary: Colors.white,
    error: colors.error,
    surface: colors.surface,
    onSurface: colors.textPrimary,
    onSurfaceVariant: colors.textSecondary,
    surfaceContainerLowest: colors.background,
    surfaceContainerLow: colors.surface,
    surfaceContainer: colors.surfaceVariant,
    surfaceContainerHigh: colors.surfaceVariant,
    surfaceContainerHighest: colors.surfaceVariant,
    outline: colors.border,
    outlineVariant: colors.border,
    surfaceTint: Colors.transparent,
  );
}

TextTheme _textTheme(TextTheme base, AppColors colors) {
  final text = base.apply(
      bodyColor: colors.textPrimary, displayColor: colors.textPrimary);
  return text.copyWith(
    displayLarge:
        text.displayLarge?.copyWith(fontSize: 32, fontWeight: FontWeight.bold),
    displayMedium:
        text.displayMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.bold),
    headlineMedium: text.headlineMedium
        ?.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
    titleLarge:
        text.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
    titleMedium:
        text.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
    bodyLarge: text.bodyLarge?.copyWith(fontSize: 16),
    bodyMedium:
        text.bodyMedium?.copyWith(fontSize: 14, color: colors.textSecondary),
    labelLarge:
        text.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
  );
}

ThemeData _controlThemes(ThemeData base, AppColors colors) {
  final scheme = base.colorScheme;
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.primary,
        minimumSize: const Size(48, 44),
        side: BorderSide(color: colors.border),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.primary,
        minimumSize: const Size(48, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary,
      foregroundColor: scheme.onPrimary,
      elevation: 4,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surfaceVariant,
      selectedColor: scheme.primaryContainer,
      labelStyle: TextStyle(color: colors.textPrimary),
      secondaryLabelStyle: TextStyle(color: scheme.onPrimaryContainer),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide.none,
    ),
    inputDecorationTheme: _inputTheme(colors),
    listTileTheme: ListTileThemeData(
        textColor: colors.textPrimary, iconColor: colors.textSecondary),
    dividerTheme: DividerThemeData(color: colors.border),
    progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary, linearTrackColor: colors.surfaceVariant),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.primary,
      selectionColor: colors.primary.withValues(alpha: 0.3),
      selectionHandleColor: colors.primary,
    ),
  );
}

InputDecorationTheme _inputTheme(AppColors colors) {
  final radius = BorderRadius.circular(12);
  return InputDecorationTheme(
    filled: true,
    fillColor: colors.surfaceVariant,
    hintStyle: TextStyle(color: colors.textSecondary),
    labelStyle: TextStyle(color: colors.textSecondary),
    border: OutlineInputBorder(borderRadius: radius),
    enabledBorder: OutlineInputBorder(
        borderRadius: radius, borderSide: BorderSide(color: colors.border)),
  );
}

ThemeData _surfaceThemes(ThemeData base, AppColors colors) {
  final dark = base.brightness == Brightness.dark;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  return base.copyWith(
    cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 2,
        shadowColor: colors.shadow,
        shape: shape),
    dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        barrierColor: const Color(0x5C1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        modalBarrierColor: const Color(0x5C1A1A1A),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        clipBehavior: Clip.antiAlias,
        surfaceTintColor: Colors.transparent),
    popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: colors.textPrimary)),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.textPrimary,
      contentTextStyle: TextStyle(color: colors.background),
      actionTextColor: dark ? const Color(0xFF8A1F18) : const Color(0xFFE8C36A),
    ),
    datePickerTheme: DatePickerThemeData(
        backgroundColor: colors.surface, surfaceTintColor: Colors.transparent),
    timePickerTheme: TimePickerThemeData(backgroundColor: colors.surface),
  );
}
