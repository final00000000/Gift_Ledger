import 'package:flutter/material.dart';
import '../services/security_service.dart';

class PrivacyAwareText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final String mask;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final String? semanticsLabel;

  const PrivacyAwareText(
    this.text, {
    super.key,
    this.style,
    this.mask = '****',
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: SecurityService().isUnlocked,
      builder: (context, isUnlocked, child) {
        // 隐藏时立即移除原文，避免过渡动画和语义树继续保留敏感内容。
        return Text(
          isUnlocked ? text : mask,
          style: style,
          maxLines: maxLines,
          overflow: overflow,
          textAlign: textAlign,
          semanticsLabel: isUnlocked ? semanticsLabel : '内容已隐藏',
        );
      },
    );
  }
}
