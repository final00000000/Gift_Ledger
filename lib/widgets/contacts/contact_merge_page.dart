import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';

import '../../models/event_book.dart';
import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../screens/event_book_detail_screen.dart';
import '../../services/ledger/ledger_service.dart';
import '../../services/security_service.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_primitives.dart';
import '../ledger/ledger_design.dart';
import 'contact_merge_summary.dart';
import '../privacy/privacy_guard.dart';
import '../privacy_aware_text.dart';
import 'contact_components.dart';

/// 字段选择只保存在预览状态，最终由数据层在同一事务内提交。
class ContactMergePage extends StatefulWidget {
  const ContactMergePage(
      {super.key, required this.source, required this.service});
  final Guest source;
  final LedgerService service;

  @override
  State<ContactMergePage> createState() => _ContactMergePageState();
}

class _ContactMergePageState extends State<ContactMergePage> {
  final _search = TextEditingController();
  List<Guest> _candidates = [];
  Guest? _target;
  List<EventBook> _blockedBooks = [];
  int _sourceCount = 0;
  int _targetCount = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  final Map<String, String?> _choices = {};

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    try {
      final contacts = await widget.service.loadContacts();
      if (mounted) {
        setState(() {
          _candidates =
              contacts.where((guest) => guest.id != widget.source.id).toList();
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = contactError(error);
        });
      }
    }
  }

  Future<void> _select(Guest target) async {
    if (_loading || _saving || !SecurityService().isUnlocked.value) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.service.loadGiftsByGuest(widget.source.id!),
        widget.service.loadGiftsByGuest(target.id!),
        widget.service.loadBooks(),
      ]);
      if (!mounted) return;
      final sourceGifts = results[0] as List<Gift>;
      final targetGifts = results[1] as List<Gift>;
      final bookIds = {...sourceGifts, ...targetGifts}
          .map((gift) => gift.eventBookId)
          .toSet();
      _choices.clear();
      for (final field in _fields(target).entries) {
        final source = field.value.$1.trim();
        final retained = field.value.$2.trim();
        _choices[field.key] = source.isEmpty || source == retained
            ? retained
            : retained.isEmpty
                ? source
                : null;
      }
      setState(() {
        _target = target;
        _sourceCount = sourceGifts.length;
        _targetCount = targetGifts.length;
        _blockedBooks = (results[2] as List<EventBook>)
            .where((book) => book.isClosed && bookIds.contains(book.id))
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = contactError(error);
        });
      }
    }
  }

  Map<String, (String, String)> _fields(Guest target) => {
        '姓名': (widget.source.name, target.name),
        '关系': (widget.source.relationship, target.relationship),
        '联系方式': (widget.source.phone ?? '', target.phone ?? ''),
        '备注': (widget.source.note ?? '', target.note ?? ''),
      };

  List<String> _aliases(Guest target) => {
        ...widget.source.aliases,
        ...target.aliases,
        widget.source.name,
        target.name,
      }.where((name) => name.isNotEmpty && name != _choices['姓名']).toList();

  Future<void> _merge() async {
    final target = _target;
    if (target == null ||
        _saving ||
        _choices.values.any((value) => value == null) ||
        _blockedBooks.isNotEmpty ||
        !SecurityService().isUnlocked.value) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final merged = target.copyWith(
      name: _choices['姓名']!,
      relationship: _choices['关系']!,
      aliases: _aliases(target),
      phone: _choices['联系方式']!.isEmpty ? null : _choices['联系方式'],
      note: _choices['备注']!.isEmpty ? null : _choices['备注'],
    );
    try {
      await widget.service.mergeContacts(
        widget.source.id!,
        target.id!,
        mergedContact: merged,
        expectedSourceStableId: widget.source.stableId,
        expectedTargetStableId: target.stableId,
      );
      if (mounted) Navigator.pop(context, merged);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = contactError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PrivacyGuard(
          child: Scaffold(
        backgroundColor: AppTheme.colors(context).background,
        appBar: AppBar(
            title: const Text('合并重复联系人'),
            backgroundColor: AppTheme.colors(context).background),
        bottomNavigationBar: _target == null ? null : _buildActions(),
        body: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _target == null
                  ? _buildCandidates()
                  : _buildPreview(_target!),
        )),
      ));

  Widget _buildCandidates() {
    final query = _search.text.trim().toLowerCase();
    final candidates = _candidates
        .where((guest) => [guest.name, ...guest.aliases]
            .any((name) => name.toLowerCase().contains(query)))
        .toList();
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const LedgerStepRail(labels: ['选择档案', '核对信息'], current: 0),
            const SizedBox(height: 18),
            Text('选择要保留的档案',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.colors(context).textPrimary)),
            const SizedBox(height: 8),
            PrivacyAwareText(
                '将“${widget.source.name}”的往来整理到另一份档案中。确认前不会修改任何记录。',
                mask: '将当前联系人的往来整理到另一份档案中。确认前不会修改任何记录。',
                style: TextStyle(
                    color: AppTheme.colors(context).textSecondary,
                    height: 1.5)),
            const SizedBox(height: 16),
            TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: ledgerInputDecoration(
                  hintText: '搜索姓名或别名',
                  prefixIcon: Icon(Icons.search,
                      color: AppTheme.colors(context).textSecondary),
                )),
            if (_error != null) ...[
              const SizedBox(height: 12),
              LedgerNoticeBanner(
                  message: _error!, tone: LedgerNoticeTone.error),
            ],
          ])),
      Expanded(
          child: candidates.isEmpty
              ? const ContactEmptyState(
                  title: '没有可合并的联系人', description: '需要另一份档案才能合并；也可以换个关键词查找。')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: candidates.length,
                  itemBuilder: (_, index) {
                    final isFirst = index == 0;
                    final isLast = index == candidates.length - 1;
                    final radius = BorderRadius.vertical(
                      top: isFirst ? const Radius.circular(16) : Radius.zero,
                      bottom: isLast ? const Radius.circular(16) : Radius.zero,
                    );
                    return Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.colors(context).surface,
                        borderRadius: radius,
                        border: Border(
                          left: BorderSide(
                              color: AppTheme.colors(context).border),
                          right: BorderSide(
                              color: AppTheme.colors(context).border),
                          top: isFirst
                              ? BorderSide(
                                  color: AppTheme.colors(context).border)
                              : BorderSide.none,
                          bottom: isLast
                              ? BorderSide(
                                  color: AppTheme.colors(context).border)
                              : BorderSide.none,
                        ),
                      ),
                      child: Column(
                        children: [
                          ContactIdentityTile(
                              contact: candidates[index],
                              duplicateName: true,
                              onTap: () => _select(candidates[index])),
                          if (!isLast)
                            Divider(
                              height: 1,
                              indent: 76,
                              endIndent: 16,
                              color: AppTheme.colors(context).border,
                            ),
                        ],
                      ),
                    );
                  })),
    ]);
  }

  Widget _buildPreview(Guest target) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        const LedgerStepRail(labels: ['选择档案', '核对信息'], current: 1),
        const SizedBox(height: 20),
        Text('合并前，再核对一次',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: LedgerColors.of(context).ink)),
        const SizedBox(height: 16),
        ContactMergeSummary(
            source: widget.source,
            target: target,
            sourceCount: _sourceCount,
            targetCount: _targetCount),
        const SizedBox(height: 24),
        Text('确认保留的信息',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.colors(context).textPrimary)),
        const SizedBox(height: 6),
        Text('有不同内容的字段，请明确选择。双方姓名会保留为可搜索别名。',
            style: TextStyle(
                color: AppTheme.colors(context).textSecondary, height: 1.5)),
        const SizedBox(height: 16),
        for (final field in _fields(target).entries)
          _fieldChoice(field.key, field.value),
        if (_aliases(target).isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ContactSection(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: PrivacyAwareText(
                    '合并后别名：${_aliases(target).join('、')}',
                    mask: '别名已隐藏',
                    style: TextStyle(
                        color: AppTheme.colors(context).accent, height: 1.5),
                  ),
                ),
              )),
        if (_blockedBooks.isNotEmpty) ...[
          const LedgerNoticeBanner(
            message: '关联了已封账活动，请先重新开启活动后再合并。',
            tone: LedgerNoticeTone.error,
            icon: Icons.lock_outline_rounded,
          ),
          ContactSection(
            child: Column(
              children: [
                for (var i = 0; i < _blockedBooks.length; i++) ...[
                  ListTile(
                      leading: Icon(Icons.lock_outline_rounded,
                          color: AppTheme.colors(context).error, size: 20),
                      title:
                          PrivacyAwareText(_blockedBooks[i].name, mask: '活动簿'),
                      subtitle: const Text('点击前往重新开启',
                          style: TextStyle(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => EventBookDetailScreen(
                                    eventBook: _blockedBooks[i])));
                        if (mounted) await _select(target);
                      }),
                  if (i < _blockedBooks.length - 1)
                    Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppTheme.colors(context).border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 8),
      ]);

  Widget _buildActions() => LedgerBottomBar(
        caption: _error != null
            ? Semantics(
                liveRegion: true,
                child: Text(_error!,
                    key: const ValueKey('contact-merge-error'),
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.colors(context).error)))
            : _blockedBooks.isNotEmpty
                ? Text('关联活动已封账，请先重新开启后再合并。',
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.colors(context).error))
                : _choices.values.any((value) => value == null)
                    ? Text('请先选择存在差异的信息。',
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: LedgerColors.of(context).muted))
                    : null,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                  key: const ValueKey('confirm-contact-merge'),
                  onPressed: _saving ||
                          _blockedBooks.isNotEmpty ||
                          _choices.values.any((v) => v == null)
                      ? null
                      : _merge,
                  style: FilledButton.styleFrom(
                    padding: ledgerButtonPadding,
                    shape: ledgerButtonShape,
                  ),
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check_rounded),
                  label: Text(_saving ? '正在合并' : '确认合并这 2 位联系人')),
              const SizedBox(height: 8),
              TextButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                            _target = null;
                            _error = null;
                          }),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: ledgerButtonShape,
                  ),
                  child: const Text('重新选择保留的档案')),
            ]),
      );

  Widget _fieldChoice(String label, (String, String) values) {
    final options = {values.$1.trim(), values.$2.trim()}
        .where((value) => value.isNotEmpty)
        .toList();
    final unresolved = options.length > 1 && _choices[label] == null;
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: options.length <= 1
            ? ContactSection(
                child: ListTile(
                    title: Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.colors(context).textSecondary)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: PrivacyAwareText(
                        options.firstOrNull ?? '未填写',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.colors(context).textPrimary),
                      ),
                    )))
            : AppSelectionField<String>(
                key: ValueKey('${_target?.id}-$label'),
                initialValue: _choices[label],
                decoration: ledgerInputDecoration(
                  labelText: '$label · 请选择',
                  enabledBorderColor: unresolved
                      ? AppTheme.colors(context).accent
                      : AppTheme.colors(context).border,
                ),
                items: options
                    .map((value) => DropdownMenuItem(
                        value: value,
                        child: PrivacyAwareText(value,
                            maxLines: 2, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) {
                        if (SecurityService().isUnlocked.value) {
                          setState(() => _choices[label] = value);
                        }
                      },
              ));
  }
}
