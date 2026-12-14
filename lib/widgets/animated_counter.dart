import 'package:flutter/material.dart';

/// 数字滚动动画组件
/// 金额数字从 0 平滑滚动到实际值，使用等宽数字避免抖动
class AnimatedCounter extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;
  final int decimalPlaces;
  final String Function(double)? formatter;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final bool scaleDown;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 700),
    this.curve = Curves.easeOutCubic,
    this.decimalPlaces = 0,
    this.formatter,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
    this.scaleDown = false,
  });

  String _formatValue(double val) {
    final safeVal = value >= 0 && val < 0 ? 0.0 : val;
    if (formatter != null) {
      return formatter!(safeVal);
    }
    return safeVal.toStringAsFixed(decimalPlaces);
  }

  TextStyle _resolveTabularStyle(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final existingFeatures = baseStyle.fontFeatures ?? const <FontFeature>[];
    final hasTabular =
        existingFeatures.contains(const FontFeature.tabularFigures());
    return baseStyle.copyWith(
      fontFeatures: hasTabular
          ? existingFeatures
          : <FontFeature>[
              ...existingFeatures,
              const FontFeature.tabularFigures()
            ],
    );
  }

  Widget _buildDisplayText(String displayText, TextStyle resolvedStyle) {
    final textWidget = Text(
      displayText,
      style: resolvedStyle,
      maxLines: maxLines,
      overflow: scaleDown ? TextOverflow.visible : overflow,
      softWrap: maxLines == null || maxLines! > 1,
      textAlign: textAlign,
    );
    if (!scaleDown) {
      return textWidget;
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: textWidget,
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedStyle = _resolveTabularStyle(context);
    final finalText = '$prefix${_formatValue(value)}$suffix';
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (disableAnimations || duration <= Duration.zero) {
      return Semantics(
        label: finalText,
        excludeSemantics: true,
        child: _buildDisplayText(finalText, resolvedStyle),
      );
    }

    // 使用 RepaintBoundary 在外层隔离数字补间动画重绘
    return RepaintBoundary(
      child: Semantics(
        label: finalText,
        excludeSemantics: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value),
          duration: duration,
          curve: curve,
          builder: (context, animatedValue, child) {
            final displayText = '$prefix${_formatValue(animatedValue)}$suffix';
            return _buildDisplayText(displayText, resolvedStyle);
          },
        ),
      ),
    );
  }

  /// 格式化金额显示
  /// 超过 10000 显示为 x.xxw
  /// 超过 1000000 显示为 x.xw
  static String formatAmount(double amount) {
    final isNegative = amount < 0;
    final absAmount = amount.abs();
    final String formatted;
    if (absAmount >= 1000000) {
      formatted = '${(absAmount / 10000).toStringAsFixed(1)}w';
    } else if (absAmount >= 10000) {
      formatted = '${(absAmount / 10000).toStringAsFixed(2)}w';
    } else {
      final rounded = absAmount.roundToDouble();
      if (rounded >= 10000) {
        formatted = '${(rounded / 10000).toStringAsFixed(2)}w';
      } else {
        formatted = absAmount.toStringAsFixed(0);
      }
    }
    return isNegative ? '-$formatted' : formatted;
  }
}

/// 带隐私保护的数字滚动动画组件
class PrivacyAwareAnimatedCounter extends StatelessWidget {
  final double value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;
  final Curve curve;
  final int decimalPlaces;
  final String Function(double)? formatter;
  final bool isUnlocked;
  final String mask;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final bool scaleDown;

  const PrivacyAwareAnimatedCounter({
    super.key,
    required this.value,
    required this.isUnlocked,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 700),
    this.curve = Curves.easeOutCubic,
    this.decimalPlaces = 0,
    this.formatter,
    this.mask = '****',
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
    this.scaleDown = false,
  });

  @override
  Widget build(BuildContext context) {
    // 锁定时不创建数字动画，也不保留带真实金额的子树。
    if (!isUnlocked) {
      final maskText = Text(
        mask,
        style: style,
        maxLines: maxLines,
        overflow: scaleDown ? TextOverflow.visible : overflow,
        textAlign: textAlign,
        semanticsLabel: '金额已隐藏',
      );
      if (!scaleDown) {
        return maskText;
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: maskText,
      );
    }
    return AnimatedCounter(
      value: value,
      style: style,
      prefix: prefix,
      suffix: suffix,
      duration: duration,
      curve: curve,
      decimalPlaces: decimalPlaces,
      formatter: formatter,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
      scaleDown: scaleDown,
    );
  }
}
