import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

const Color ledgerBorderColor = Color(0xFFECE5DC);
const Color ledgerVerifiedColor = Color(0xFF386748);
const List<FontFeature> ledgerTabularFigures = [FontFeature.tabularFigures()];

const EdgeInsets ledgerButtonPadding =
    EdgeInsets.symmetric(horizontal: 16, vertical: 14);
final OutlinedBorder ledgerButtonShape =
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

enum LedgerNoticeTone { info, warning, error, success }

class LedgerSheetHandle extends StatelessWidget {
  const LedgerSheetHandle({super.key, this.margin});

  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 36,
          height: 4,
          margin: margin ?? const EdgeInsets.only(top: 12, bottom: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFD5C7B6),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      );
}

class LedgerNoticeBanner extends StatelessWidget {
  const LedgerNoticeBanner({
    super.key,
    required this.message,
    this.tone = LedgerNoticeTone.info,
    this.icon,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final String message;
  final LedgerNoticeTone tone;
  final IconData? icon;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final (Color accent, Color textColor, IconData defaultIcon) = switch (tone) {
      LedgerNoticeTone.error => (
          AppTheme.errorColor,
          AppTheme.errorColor,
          Icons.error_outline_rounded,
        ),
      LedgerNoticeTone.warning => (
          AppTheme.accentColor,
          AppTheme.accentTextColor,
          Icons.warning_amber_rounded,
        ),
      LedgerNoticeTone.success => (
          ledgerVerifiedColor,
          ledgerVerifiedColor,
          Icons.check_circle_outline_rounded,
        ),
      LedgerNoticeTone.info => (
          AppTheme.primaryColor,
          AppTheme.textPrimary,
          Icons.info_outline_rounded,
        ),
    };

    final banner = Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon ?? defaultIcon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (tone == LedgerNoticeTone.error) {
      return Semantics(liveRegion: true, child: banner);
    }
    return banner;
  }
}

class LedgerStatusTag extends StatelessWidget {
  const LedgerStatusTag({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.backgroundColor,
    this.borderColor,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: backgroundColor ?? color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: borderColor ?? color.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                  fontFeatures: ledgerTabularFigures,
                ),
              ),
            ),
          ],
        ),
      );
}

InputDecoration ledgerInputDecoration({
  String? labelText,
  String? hintText,
  String? prefixText,
  Widget? prefixIcon,
  String? errorText,
  int? errorMaxLines,
  Color fillColor = Colors.white,
  Color enabledBorderColor = AppTheme.cloudGray,
  double radius = 12,
  EdgeInsetsGeometry contentPadding =
      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
}) =>
    InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixText: prefixText,
      prefixIcon: prefixIcon,
      errorText: errorText,
      errorMaxLines: errorMaxLines,
      filled: true,
      fillColor: fillColor,
      contentPadding: contentPadding,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(radius)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: enabledBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: AppTheme.errorColor),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: AppTheme.errorColor, width: 1.5),
      ),
    );
