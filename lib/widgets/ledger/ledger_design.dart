import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'ledger_primitives.dart';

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
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: context.ledgerColors.ink))),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ]),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: context.ledgerColors.muted)),
          ],
        ],
      );
}

class LedgerSurface extends StatelessWidget {
  const LedgerSurface(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(20),
      this.color});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
            color: color ?? context.ledgerColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.ledgerColors.line)),
        child: child,
      );
}

class LedgerBottomBar extends StatelessWidget {
  const LedgerBottomBar({super.key, required this.child, this.caption});
  final Widget child;
  final Widget? caption;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: context.ledgerColors.surface,
            border: Border(top: BorderSide(color: context.ledgerColors.line))),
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
        final color =
            active ? context.ledgerColors.red : context.ledgerColors.muted;
        return Semantics(
            selected: active,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: active
                          ? context.ledgerColors.red
                          : context.ledgerColors.inset,
                      shape: BoxShape.circle),
                  child: done
                      ? Icon(Icons.check_rounded,
                          size: 14, color: context.ledgerColors.green)
                      : Text('${index + 1}',
                          style: TextStyle(
                              fontSize: 12,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? context.ledgerColors.onRed
                                  : context.ledgerColors.muted))),
              const SizedBox(width: 6),
              Text(labels[index],
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: color)),
            ]));
      }));
}
