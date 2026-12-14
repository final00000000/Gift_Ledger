import 'package:flutter/material.dart';

import '../../models/ledger/paste_preview.dart';
import '../../services/ledger/paste_parser.dart';
import '../ledger/ledger_design.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy/privacy_guard.dart';

class PasteLineEditor extends StatefulWidget {
  const PasteLineEditor({super.key, required this.line});

  final PasteLine line;

  @override
  State<PasteLineEditor> createState() => _PasteLineEditorState();
}

class _PasteLineEditorState extends State<PasteLineEditor> {
  late final _controller = TextEditingController(text: widget.line.source);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final preview = parsePasteText(_controller.text);
    final error = preview.error ??
        (preview.lines.length != 1
            ? '请在这里仅填写一笔记录。'
            : preview.lines.single.error);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) => PrivacyGuard(
        child: SingleChildScrollView(
            child: Padding(
          padding: EdgeInsets.fromLTRB(
              24, 24, 24, MediaQuery.viewInsetsOf(context).bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LedgerSheetHandle(margin: EdgeInsets.only(bottom: 20)),
              Text('修改第 ${widget.line.lineNumber} 行',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: LedgerColors.of(context).ink)),
              const SizedBox(height: 6),
              Text('修改后会重新检查金额和重复项。',
                  style: TextStyle(
                      fontSize: 14, color: LedgerColors.of(context).muted)),
              const SizedBox(height: 20),
              TextField(
                key: const ValueKey('paste-line-editor'),
                controller: _controller,
                maxLength: 200,
                autofocus: true,
                onSubmitted: (_) => _save(),
                style: TextStyle(
                    fontSize: 16, color: LedgerColors.of(context).ink),
                decoration: ledgerInputDecoration(
                  labelText: '姓名 金额',
                  hintText: '张三 500',
                  errorText: _error,
                  errorMaxLines: 3,
                  fillColor: LedgerColors.of(context).surface,
                  enabledBorderColor: LedgerColors.of(context).line,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 50),
                      padding: ledgerButtonPadding,
                      shape: ledgerButtonShape),
                  child: const Text('保存修改')),
            ],
          ),
        )),
      );
}
