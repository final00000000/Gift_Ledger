import 'package:flutter/material.dart';

import '../services/reminder_service.dart';
import '../services/template_service.dart';
import '../utils/money_format.dart';
import '../utils/share_origin.dart';
import 'app_dialog.dart';
import 'app_selection.dart';
import 'ledger/ledger_design.dart';
import 'privacy_aware_text.dart';
import 'privacy/privacy_guard.dart';

class ReminderComposer extends StatefulWidget {
  const ReminderComposer(
      {super.key,
      required this.templates,
      required this.recipient,
      required this.eventType,
      required this.amount,
      required this.initialFuzzyAmount,
      required this.onShare,
      required this.onCopy});
  final List<String> templates;
  final String recipient;
  final String eventType;
  final double amount;
  final bool initialFuzzyAmount;
  final Future<bool> Function(String text, Rect origin) onShare;
  final Future<bool> Function(String text) onCopy;

  @override
  State<ReminderComposer> createState() => _ReminderComposerState();
}

class _ReminderComposerState extends State<ReminderComposer> {
  final _occasion = TextEditingController();
  late bool _fuzzy = widget.initialFuzzyAmount;
  int _selected = 0;
  bool _busy = false;
  String? _error;

  List<String> get _templates => widget.templates.isEmpty
      ? TemplateService.defaultTemplates
      : widget.templates;
  String get _template => _templates[_selected];
  String get _preview => _template
      .replaceAll('{对方}', widget.recipient)
      .replaceAll('{事件}', widget.eventType)
      .replaceAll(
          '{金额}',
          _fuzzy
              ? ReminderService().fuzzyAmount(widget.amount)
              : '${formatMoney(widget.amount)}元')
      .replaceAll('{我的事件}',
          _occasion.text.trim().isEmpty ? '活动' : _occasion.text.trim());

  @override
  void dispose() {
    _occasion.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final value = await showAppChoiceSheet<int>(
        context: context,
        title: '选择话术风格',
        subtitle: '先选一种语气，再确认要分享的内容',
        selected: _selected,
        choices: [
          for (var i = 0; i < _templates.length; i++)
            AppChoice(
                value: i,
                label: Text(TemplateService.styleFor(_templates[i], index: i)),
                subtitle: PrivacyAwareText(_templates[i], mask: '模板内容已隐藏'))
        ]);
    if (value != null && mounted) setState(() => _selected = value);
  }

  Future<void> _perform(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final completed = await action();
      if (completed && mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => _error = '操作未完成，请稍后重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: const Text('生成提醒话术'),
        content: PrivacyGuard(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text('把心意说得自然一点',
                  style: TextStyle(
                      color: LedgerColors.of(context).muted, fontSize: 13)),
              const SizedBox(height: 18),
              Material(
                  color: LedgerColors.of(context).redSoft,
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    key: const ValueKey('reminder-template-selector'),
                    enabled: !_busy,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    leading: Icon(Icons.auto_awesome_outlined,
                        color: LedgerColors.of(context).red),
                    title: Text(
                        TemplateService.styleFor(_template, index: _selected),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const Text('选择模板 · 查看完整话术'),
                    trailing: const Icon(Icons.expand_more_rounded),
                    onTap: _choose,
                  )),
              if (widget.templates.isEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('尚未保存模板，本次使用内置风格。',
                        style: TextStyle(
                            fontSize: 12,
                            color: LedgerColors.of(context).muted))),
              if (_template.contains('{我的事件}')) ...[
                const SizedBox(height: 16),
                TextField(
                    controller: _occasion,
                    enabled: !_busy,
                    maxLength: 40,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '我的活动',
                      hintText: '例如：婚礼、乔迁、生日',
                      counterText: '',
                      filled: true,
                      fillColor: LedgerColors.of(context).paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: LedgerColors.of(context).line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: LedgerColors.of(context).line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: LedgerColors.of(context).red,
                          width: 1.5,
                        ),
                      ),
                    )),
              ],
              const SizedBox(height: 20),
              Text('话术预览',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: LedgerColors.of(context).muted)),
              const SizedBox(height: 8),
              LedgerSurface(
                  padding: const EdgeInsets.all(16),
                  color: LedgerColors.of(context).paper,
                  child: PrivacyAwareText(_preview,
                      mask: '金额和姓名已隐藏',
                      style: TextStyle(
                          fontSize: 16,
                          height: 1.8,
                          color: LedgerColors.of(context).ink))),
              if (_template.contains('{金额}')) ...[
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('模糊金额', style: TextStyle(fontSize: 14)),
                    subtitle:
                        const Text('例如：千把块', style: TextStyle(fontSize: 12)),
                    value: _fuzzy,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _fuzzy = value)),
              ],
              if (_error != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error))),
            ])),
        actions: [
          OutlinedButton.icon(
              onPressed:
                  _busy ? null : () => _perform(() => widget.onCopy(_preview)),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('复制话术')),
          Builder(
              builder: (buttonContext) => FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () {
                          final origin = shareOriginFor(buttonContext);
                          _perform(() => widget.onShare(_preview, origin));
                        },
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('分享'))),
        ],
      );
}
