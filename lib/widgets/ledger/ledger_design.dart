import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'ledger_primitives.dart';

/// 新礼簿页面共用的轻量排版，不引入图片、滤镜或常驻动画。
class LedgerColors {
  static const paper = Color(0xFFFAF8F5);
  static const surface = Color(0xFFFFFDFC);
  static const inset = Color(0xFFF3EEE7);
  static const ink = Color(0xFF302925);
  static const muted = Color(0xFF756B63);
  static const line = Color(0xFFE8E0D7);
  static const red = AppTheme.primaryColor;
  static const redSoft = Color(0xFFF8EAE7);
  static const green = Color(0xFF35624A);
}

class LedgerSectionHeading extends StatelessWidget {
  const LedgerSectionHeading(
      {super.key, required this.title, this.trailing, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: LedgerColors.ink))),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ]),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!,
                style: const TextStyle(
                    fontSize: 14, height: 1.5, color: LedgerColors.muted)),
          ],
        ],
      );
}

class LedgerSurface extends StatelessWidget {
  const LedgerSurface(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(20),
      this.color = LedgerColors.surface});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: LedgerColors.line)),
        child: child,
      );
}

class LedgerBottomBar extends StatelessWidget {
  const LedgerBottomBar({super.key, required this.child, this.caption});
  final Widget child;
  final Widget? caption;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            color: LedgerColors.surface,
            border: Border(top: BorderSide(color: LedgerColors.line))),
        child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (caption != null) ...[
                            caption!,
                            const SizedBox(height: 10)
                          ],
                          Theme(
                              data: Theme.of(context).copyWith(
                                  filledButtonTheme: FilledButtonThemeData(
                                      style: FilledButton.styleFrom(
                                          minimumSize: const Size(48, 50),
                                          padding: ledgerButtonPadding,
                                          shape: ledgerButtonShape))),
                              child: child),
                        ]),
                  )),
            )),
      );
}

class LedgerStepRail extends StatelessWidget {
  const LedgerStepRail(
      {super.key, required this.labels, required this.current});
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) => Wrap(
      spacing: 16,
      runSpacing: 10,
      children: List.generate(labels.length, (index) {
        final active = index == current;
        final done = index < current;
        final color = active ? LedgerColors.red : LedgerColors.muted;
        return Semantics(
            selected: active,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: active ? LedgerColors.red : LedgerColors.inset,
                      shape: BoxShape.circle),
                  child: done
                      ? const Icon(Icons.check_rounded,
                          size: 14, color: LedgerColors.green)
                      : Text('${index + 1}',
                          style: TextStyle(
                              fontSize: 12,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              color:
                                  active ? Colors.white : LedgerColors.muted))),
              const SizedBox(width: 6),
              Text(labels[index],
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: color)),
            ]));
      }));
}
