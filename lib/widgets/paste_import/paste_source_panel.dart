import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

import '../../services/ledger/paste_parser.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';

class PasteSourcePanel extends StatelessWidget {
  const PasteSourcePanel({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LedgerSectionHeading(
            title: '一行一笔，先核对再入账', subtitle: '粘贴姓名与金额，下一步检查错误和重复项。'),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('paste-source'),
          controller: controller,
          minLines: 5,
          maxLines: 12,
          maxLength: maxPasteCharacters,
          keyboardType: TextInputType.multiline,
          style: TextStyle(
              fontSize: 16,
              height: 1.7,
              color: context.ledgerColors.ink,
              fontFeatures: ledgerTabularFigures),
          decoration: ledgerInputDecoration(
            context,
            hintText: '张三 500\n李四 800.50\n王五 1000',
            labelText: '姓名与金额',
            fillColor: context.ledgerColors.surface,
            enabledBorderColor: context.ledgerColors.line,
            contentPadding: const EdgeInsets.all(16),
          ).copyWith(alignLabelWithHint: true, counterText: ''),
        ),
        const SizedBox(height: 12),
        Text(
          '空格、Tab 或逗号分隔，金额可带 ¥。\n最多 $maxPasteLines 行；姓名中请勿使用分隔符。',
          style: TextStyle(
              fontSize: 13, height: 1.5, color: context.ledgerColors.muted),
        ),
      ],
    );
  }
}
