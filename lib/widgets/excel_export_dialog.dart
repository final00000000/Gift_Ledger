import 'package:flutter/material.dart';

import '../models/excel_export.dart';
import '../services/security_service.dart';
import 'app_dialog.dart';
import 'app_selection.dart';
import 'ledger/ledger_design.dart';
import 'privacy/privacy_guard.dart';
import 'privacy_aware_text.dart';

/// 选择 Excel 明细表范围。返回 null 表示取消。
class ExcelExportDialog extends StatefulWidget {
  const ExcelExportDialog({super.key, required this.options});

  final ExcelExportOptions options;

  static Future<ExcelExportFilter?> show(
    BuildContext context, {
    required ExcelExportOptions options,
  }) =>
      showDialog<ExcelExportFilter>(
        context: context,
        useRootNavigator: true,
        builder: (_) => ExcelExportDialog(options: options),
      );

  @override
  State<ExcelExportDialog> createState() => _ExcelExportDialogState();
}

class _ExcelExportDialogState extends State<ExcelExportDialog> {
  final _security = SecurityService();
  int _year = 0;
  int _bookId = 0;
  bool _choiceOpen = false;
  bool _closingForLock = false;

  @override
  void initState() {
    super.initState();
    _security.isUnlocked.addListener(_handlePrivacyChange);
  }

  @override
  void dispose() {
    _security.isUnlocked.removeListener(_handlePrivacyChange);
    super.dispose();
  }

  void _handlePrivacyChange() {
    if (_security.isUnlocked.value || _closingForLock || !mounted) return;
    _closingForLock = true;
    FocusManager.instance.primaryFocus?.unfocus();
    final navigator = Navigator.of(context, rootNavigator: true);
    if (_choiceOpen) navigator.pop();
    navigator.pop();
  }

  Future<void> _chooseYear() async {
    final choices = <AppChoice<int>>[
      const AppChoice(
        value: 0,
        label: Text('全部年份'),
        icon: Icons.calendar_month_outlined,
      ),
      for (final year in widget.options.years)
        AppChoice(
          value: year,
          label: Text('$year 年'),
          icon: Icons.calendar_today_outlined,
        ),
    ];
    final selected = await _choose('选择年份', choices, _year);
    if (!mounted ||
        _closingForLock ||
        !_security.isUnlocked.value ||
        selected == null) {
      return;
    }
    setState(() => _year = selected);
  }

  Future<void> _chooseBook() async {
    final choices = <AppChoice<int>>[
      const AppChoice(
        value: 0,
        label: Text('全部礼簿与日常记录'),
        icon: Icons.menu_book_outlined,
      ),
      for (final book in widget.options.books)
        AppChoice(
          value: book.id!,
          label: PrivacyAwareText(book.name, semanticsLabel: book.name),
          subtitle: PrivacyAwareText(
            '${book.type} · ${_date(book.date)}${book.isClosed ? ' · 已封账' : ''}',
            semanticsLabel:
                '${book.type}，${_date(book.date)}${book.isClosed ? '，已封账' : ''}',
          ),
          icon: Icons.menu_book_outlined,
        ),
    ];
    final selected = await _choose('选择礼簿', choices, _bookId);
    if (!mounted ||
        _closingForLock ||
        !_security.isUnlocked.value ||
        selected == null) {
      return;
    }
    setState(() => _bookId = selected);
  }

  Future<int?> _choose(
    String title,
    List<AppChoice<int>> choices,
    int selected,
  ) async {
    if (!_security.isUnlocked.value || _choiceOpen) return null;
    setState(() => _choiceOpen = true);
    try {
      return await showAppChoiceSheet<int>(
        context: context,
        title: title,
        selected: selected,
        choices: choices,
      );
    } finally {
      if (mounted) setState(() => _choiceOpen = false);
    }
  }

  String _yearLabel() => _year == 0 ? '全部年份' : '$_year 年';

  String _bookLabel() {
    if (_bookId == 0) return '全部礼簿与日常记录';
    final book =
        widget.options.books.firstWhere((value) => value.id == _bookId);
    return book.name;
  }

  String _date(DateTime value) =>
      '${value.year}.${value.month.toString().padLeft(2, '0')}.${value.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => PrivacyGuard(
        child: AppDialog(
          title: const Text('导出 Excel 表格'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '导出明细表格，便于查看和编辑。Excel 不包含凭证、还礼关联或完整身份信息。完整备份请使用 JSON。',
              ),
              const SizedBox(height: 18),
              _SelectionTile(
                key: const ValueKey('excel-export-year'),
                label: '年份',
                value: _yearLabel(),
                onTap: _chooseYear,
              ),
              const SizedBox(height: 12),
              _SelectionTile(
                key: const ValueKey('excel-export-book'),
                label: '礼簿',
                value: _bookLabel(),
                onTap: _chooseBook,
              ),
              const SizedBox(height: 12),
              Text(
                '同时选择年份和礼簿时，仅导出同时符合条件的记录。',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: LedgerColors.of(context).muted,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const ValueKey('excel-export-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              key: const ValueKey('excel-export-confirm'),
              onPressed: () => Navigator.of(context).pop(ExcelExportFilter(
                year: _year == 0 ? null : _year,
                eventBookId: _bookId == 0 ? null : _bookId,
              )),
              child: const Text('导出表格'),
            ),
          ],
        ),
      );
}

class _SelectionTile extends StatelessWidget {
  const _SelectionTile({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$label，$value',
        child: Material(
          color: LedgerColors.of(context).paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: LedgerColors.of(context).line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            color: LedgerColors.of(context).muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        PrivacyAwareText(
                          value,
                          semanticsLabel: value,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            color: LedgerColors.of(context).ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.expand_more_rounded,
                    color: LedgerColors.of(context).muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
