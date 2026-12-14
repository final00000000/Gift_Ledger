import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/event_book.dart';
import '../models/ledger/paste_preview.dart';
import '../models/ledger/model_values.dart';
import '../services/ledger/paste_parser.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ledger/ledger_design.dart';
import '../widgets/ledger/ledger_primitives.dart';
import '../widgets/paste_import/paste_defaults_panel.dart';
import '../widgets/paste_import/paste_line_editor.dart';
import '../widgets/paste_import/paste_preview_row.dart';
import '../widgets/paste_import/paste_source_panel.dart';
import '../widgets/paste_import/paste_summary.dart';
import '../widgets/privacy/privacy_guard.dart';
import '../widgets/privacy_aware_text.dart';
import '../widgets/add_record/payment_method_field.dart';

const _paymentMethods = PaymentMethods.labels;

/// 只负责名单核对；调用方在一次事务内检查封账、确认联系人身份并写入。
class PasteImportScreen extends StatefulWidget {
  const PasteImportScreen({
    super.key,
    required this.eventBook,
    required this.onSubmit,
    this.initialIsReceived = true,
    this.initialPaymentMethod = 'unknown',
    this.onResetReview,
  });

  final EventBook eventBook;
  final Future<void> Function(List<PasteRecord>) onSubmit;
  final bool initialIsReceived;
  final String initialPaymentMethod;
  final VoidCallback? onResetReview;

  @override
  State<PasteImportScreen> createState() => _PasteImportScreenState();
}

class _PasteImportScreenState extends State<PasteImportScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  PastePreview? _preview;
  PasteSelection? _selection;
  List<PasteLine> _visibleLines = const [];
  Set<int> _excluded = {};
  Set<int> _confirmedDuplicates = {};
  final _rowPayments = <int, String>{};
  late bool _isReceived;
  late String _paymentMethod;
  bool _parsing = false;
  bool _submitting = false;
  bool _onlyNeedsReview = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _isReceived = widget.initialIsReceived;
    _paymentMethod = _paymentMethods.containsKey(widget.initialPaymentMethod)
        ? widget.initialPaymentMethod
        : 'unknown';
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _parse({bool resetSelection = true}) async {
    if (_parsing || _submitting || !SecurityService().isUnlocked.value) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _parsing = true;
      _error = null;
    });
    try {
      final source = _input.text;
      final result = source.length > 8000 && source.length <= maxPasteCharacters
          ? await compute(parsePasteText, source)
          : parsePasteText(source);
      if (!mounted) return;
      setState(() {
        if (result.error != null) {
          _error = result.error;
        } else {
          _preview = result;
          if (resetSelection) {
            _excluded = {};
            _rowPayments.clear();
            widget.onResetReview?.call();
          }
          _confirmedDuplicates = {};
          _refreshSelection();
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = '名单暂时无法解析，请检查内容后重试。');
    } finally {
      if (mounted) {
        setState(() => _parsing = false);
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    }
  }

  void _refreshSelection() {
    _selection = PasteSelection(
      lines: _preview!.lines,
      excludedLines: _excluded,
      confirmedDuplicates: _confirmedDuplicates,
    );
    _refreshVisibleLines();
  }

  void _refreshVisibleLines() {
    _visibleLines = !_onlyNeedsReview
        ? _preview!.lines
        : _preview!.lines.where((line) {
            return !_excluded.contains(line.lineNumber) &&
                (line.error != null ||
                    (_selection!.duplicateLines.contains(line.lineNumber) &&
                        !_confirmedDuplicates.contains(line.lineNumber)));
          }).toList(growable: false);
  }

  void _toggleExcluded(int lineNumber) {
    setState(() {
      _excluded = _excluded.contains(lineNumber)
          ? ({..._excluded}..remove(lineNumber))
          : {..._excluded, lineNumber};
      _refreshSelection();
      _error = null;
    });
  }

  Future<void> _editLine(PasteLine line) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PasteLineEditor(line: line),
    );
    if (result == null || !mounted) return;
    if (parsePasteText(result).lines.single.record?.name != line.record?.name) {
      _rowPayments.remove(line.lineNumber);
    }
    final rawLines =
        _input.text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    rawLines[line.lineNumber - 1] = result;
    _input.text = rawLines.join('\n');
    _excluded = {..._excluded}..remove(line.lineNumber);
    await _parse(resetSelection: false);
  }

  Future<void> _submit() async {
    final selection = _selection;
    if (_submitting ||
        selection == null ||
        selection.records.isEmpty ||
        selection.invalidCount > 0 ||
        !SecurityService().isUnlocked.value) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final records = selection.records
          .map((record) => record.withDefaults(
              isReceived: _isReceived,
              paymentMethod: _rowPayments[record.lineNumber] ?? _paymentMethod))
          .toList(growable: false);
      await widget.onSubmit(records);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        final message = error is StateError ? error.message : '请检查活动状态后重试';
        setState(() => _error = '本次名单尚未录入，填写内容已保留。$message');
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PrivacyGuard(
        child: PopScope(
          canPop: !_submitting && !_parsing,
          child: Scaffold(
            backgroundColor: AppTheme.colors(context).background,
            appBar: AppBar(
              backgroundColor: AppTheme.colors(context).background,
              title: const Text('粘贴名单'),
              actions: [
                if (_preview != null)
                  TextButton(
                    onPressed: _submitting || _parsing
                        ? null
                        : () => setState(() {
                              _preview = null;
                              _selection = null;
                              _error = null;
                            }),
                    child: const Text('重新编辑'),
                  ),
              ],
            ),
            body: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: AbsorbPointer(
                  absorbing: _parsing || _submitting,
                  child: _buildBody(),
                ),
              ),
            ),
            bottomNavigationBar: _buildFooter(),
          ),
        ),
      );

  Widget _buildBody() {
    final preview = _preview;
    final lines = _visibleLines;
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          sliver: SliverToBoxAdapter(child: _buildHeader()),
        ),
        if (preview == null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            sliver:
                SliverToBoxAdapter(child: PasteSourcePanel(controller: _input)),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: lines.length,
              itemBuilder: (context, index) => _buildLine(lines[index]),
            ),
          ),
          if (lines.isEmpty)
            const SliverToBoxAdapter(
                child: Padding(
              padding: EdgeInsets.all(32),
              child:
                  Text('需要核对的项目已处理，可以查看全部名单后确认。', textAlign: TextAlign.center),
            )),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ],
    );
  }

  Widget _buildHeader() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LedgerStepRail(
            labels: const ['粘贴', '核对'],
            current: _preview == null ? 0 : 1,
          ),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.menu_book_outlined,
                  size: 19, color: LedgerColors.of(context).muted),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PrivacyAwareText(widget.eventBook.name,
                  mask: '活动簿',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: LedgerColors.of(context).ink)),
            ),
          ]),
          const SizedBox(height: 12),
          _buildDefaults(),
          if (_selection != null) ...[
            const SizedBox(height: 12),
            PasteSummary(selection: _selection!),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final label = Text('名单明细 · ${_visibleLines.length} 行',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: LedgerColors.of(context).ink));
                final filter = FilterChip(
                  label: const Text('只看需处理'),
                  selected: _onlyNeedsReview,
                  showCheckmark: true,
                  backgroundColor: LedgerColors.of(context).surface,
                  selectedColor: LedgerColors.of(context).redSoft,
                  side: BorderSide(color: LedgerColors.of(context).line),
                  labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13, color: LedgerColors.of(context).ink),
                  onSelected: (value) => setState(() {
                    _onlyNeedsReview = value;
                    _refreshVisibleLines();
                  }),
                );
                if (constraints.maxWidth < 310 ||
                    MediaQuery.textScalerOf(context).scale(14) > 18) {
                  return Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [label, filter]);
                }
                return Row(children: [Expanded(child: label), filter]);
              },
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            LedgerNoticeBanner(
                message: _error!,
                tone: LedgerNoticeTone.error,
                margin: EdgeInsets.zero),
          ],
          if (_parsing)
            const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator()),
        ],
      );

  Widget _buildDefaults() => PasteDefaultsPanel(
        isReceived: _isReceived,
        paymentMethod: _paymentMethod,
        paymentMethods: _paymentMethods,
        compact: _selection != null,
        enabled: !_submitting && !_parsing,
        onReceivedChanged: (value) => setState(() => _isReceived = value),
        onPaymentChanged: (value) => setState(() => _paymentMethod = value),
      );

  Widget _buildLine(PasteLine line) => IgnorePointer(
        ignoring: _submitting || _parsing,
        child: PastePreviewRow(
          line: line,
          isExcluded: _excluded.contains(line.lineNumber),
          isDuplicate: _selection!.duplicateLines.contains(line.lineNumber),
          isConfirmed: _confirmedDuplicates.contains(line.lineNumber),
          deferDuplicateReview: true,
          paymentField: PaymentMethodField(
            key: ValueKey('paste-payment-${line.lineNumber}'),
            value: _rowPayments[line.lineNumber] ?? 'default',
            defaultValue: _paymentMethod,
            onChanged: (value) => setState(() {
              if (value == 'default') {
                _rowPayments.remove(line.lineNumber);
              } else {
                _rowPayments[line.lineNumber] = value;
              }
            }),
          ),
          onEdit: () => _editLine(line),
          onToggleExcluded: () => _toggleExcluded(line.lineNumber),
          onConfirmDuplicate: () => setState(() {
            _confirmedDuplicates = {..._confirmedDuplicates, line.lineNumber};
            _refreshSelection();
          }),
        ),
      );

  Widget _buildFooter() => LedgerBottomBar(
        child: FilledButton.icon(
          onPressed: _parsing || _submitting
              ? null
              : _preview == null
                  ? _parse
                  : _selection!.records.isNotEmpty &&
                          _selection!.invalidCount == 0
                      ? _submit
                      : null,
          icon: Icon(_preview == null
              ? Icons.fact_check_outlined
              : Icons.check_rounded),
          label: Text(_submitting
              ? '正在录入，请稍候'
              : _parsing
                  ? '正在解析'
                  : _preview == null
                      ? '核对名单'
                      : '确认录入 ${_selection!.records.length} 笔'),
        ),
      );
}
