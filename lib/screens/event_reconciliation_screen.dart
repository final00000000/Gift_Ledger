import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';

import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/model_values.dart';
import '../services/ledger/ledger_service.dart';
import '../services/ledger/ledger_snapshot.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../utils/security_unlock.dart';
import '../widgets/events/reconciliation_channel_card.dart';
import '../widgets/events/reconciliation_values.dart';
import '../widgets/ledger/ledger_primitives.dart';
import '../widgets/ledger/ledger_design.dart';
import '../widgets/privacy/privacy_guard.dart';
import '../widgets/privacy_aware_text.dart';

class EventReconciliationScreen extends StatefulWidget {
  const EventReconciliationScreen(
      {super.key, required this.eventBook, this.service});
  final EventBook eventBook;
  final LedgerService? service;

  @override
  State<EventReconciliationScreen> createState() =>
      _EventReconciliationScreenState();
}

class _EventReconciliationScreenState extends State<EventReconciliationScreen> {
  late final _service = widget.service ?? const LedgerService();
  EventBook? _book;
  List<Gift> _gifts = const [];
  List<ReconciliationChannel> _channels = const [];
  final _actual = <String, TextEditingController>{};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _actual.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = widget.eventBook.id!;
      final book = await _service.loadBook(id);
      final gifts = await _service.loadBookGifts(id);
      if (book == null) throw StateError('活动簿已不存在');
      if (!mounted) return;
      for (final controller in _actual.values) {
        controller.dispose();
      }
      _actual.clear();
      _channels = groupReconciliation(gifts);
      for (final channel in _channels) {
        _actual[channel.key] = TextEditingController();
      }
      setState(() {
        _book = book;
        _gifts = gifts;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '暂时无法读取活动，请重试';
          _loading = false;
        });
      }
    }
  }

  bool get _canClose =>
      !_saving &&
      _channels.isNotEmpty &&
      _channels.every((channel) =>
          channel.method != 'unknown' &&
          parseReconciliationCents(_actual[channel.key]!.text) ==
              channel.amountCents);

  int get _verifiedCount => _channels
      .where((channel) =>
          channel.method != 'unknown' &&
          parseReconciliationCents(_actual[channel.key]?.text ?? '') ==
              channel.amountCents)
      .length;

  Future<void> _changeClosed() async {
    final book = _book;
    if (book == null || _saving || (!book.isClosed && !_canClose)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(book.isClosed ? '重新开启活动簿？' : '确认核对并封账？'),
        content: Text(book.isClosed
            ? '重新开启后可以修改记录。再次封账前，需要重新核对所有渠道。'
            : '已核对 ${_gifts.length} 笔记录。封账后，礼金、联系人归属和凭证均不可修改，需先重新开启。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(book.isClosed ? '重新开启' : '确认封账')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // 当前会话已解锁时无需重复读取安全存储；确认过程中重锁才再次验证。
    final security = SecurityService();
    if (!security.isUnlocked.value && !await security.ensureUnlocked(context)) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _service.setBookClosed(book.id!, !book.isClosed,
          expectedBookDigest: bookReviewDigest(book, _gifts));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '记录可能已变更，或本次操作未完成。请刷新后重新核对。';
          _saving = false;
        });
      }
    }
  }

  Future<void> _viewChannel(ReconciliationChannel channel) async {
    Map<int, Guest> contacts;
    try {
      contacts = {
        for (final guest in await _service.loadContacts()) guest.id!: guest
      };
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法加载联系人，请重试');
      return;
    }
    if (!mounted) return;
    final records = _gifts
        .where((gift) =>
            gift.paymentMethod == channel.method &&
            gift.isReceived == channel.isReceived)
        .toList();
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PrivacyGuard(
          child: _ChannelRecords(
              channel: channel,
              records: records,
              contacts: contacts,
              readOnly: _book?.isClosed ?? true,
              service: _service)),
    );
    if (changed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final showFooter = !_loading && _book != null && _channels.isNotEmpty;
    return PrivacyGuard(
      child: Scaffold(
        backgroundColor: AppTheme.colors(context).background,
        appBar: AppBar(
          title: const Text('活动核账'),
          backgroundColor: AppTheme.colors(context).background,
          actions: [
            IconButton(
                onPressed: _saving ? null : _load,
                tooltip: '刷新并重新核对',
                icon: const Icon(Icons.refresh)),
          ],
        ),
        bottomNavigationBar: !showFooter
            ? null
            : LedgerBottomBar(
                caption: !_book!.isClosed
                    ? Text(_canClose ? '各项金额一致，可以封账' : '所有渠道金额一致且无未分类记录后，可以封账。',
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: _canClose
                                ? LedgerColors.of(context).green
                                : LedgerColors.of(context).muted))
                    : Text('重新开启后可以继续修改，再次封账前需重新核对。',
                        style: TextStyle(
                            fontSize: 13,
                            color: LedgerColors.of(context).muted)),
                child: FilledButton.icon(
                  onPressed: _saving || (!_book!.isClosed && !_canClose)
                      ? null
                      : _changeClosed,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_book!.isClosed
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded),
                  label: Text(_saving
                      ? '正在保存…'
                      : _book!.isClosed
                          ? '重新开启活动簿'
                          : '核对完成，封账'),
                ),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        children: [
                          if (_book != null) _buildBookSummaryCard(),
                          if (_error != null)
                            LedgerNoticeBanner(
                              message: _error!,
                              tone: LedgerNoticeTone.error,
                            ),
                          if (_channels.isEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 24, vertical: 40),
                              decoration: BoxDecoration(
                                color: AppTheme.colors(context).surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: AppTheme.colors(context).border),
                              ),
                              child: Column(
                                children: [
                                  Icon(Icons.fact_check_outlined,
                                      size: 36,
                                      color: AppTheme.colors(context)
                                          .textSecondary),
                                  const SizedBox(height: 12),
                                  Text('还没有记录，录入后即可开始核账',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          color: AppTheme.colors(context)
                                              .textSecondary)),
                                ],
                              ),
                            ),
                          if (_channels
                              .any((channel) => channel.method == 'unknown'))
                            const LedgerNoticeBanner(
                              message: '有未分类记录，请先进入渠道记录补齐收付款方式，再进行封账。',
                              tone: LedgerNoticeTone.warning,
                            ),
                          for (final channel in _channels)
                            ReconciliationChannelCard(
                                channel: channel,
                                controller: _actual[channel.key]!,
                                readOnly: _book?.isClosed ?? true,
                                onChanged: () => setState(() {}),
                                onViewRecords: () => _viewChannel(channel)),
                        ]))),
      ),
    );
  }

  Widget _buildBookSummaryCard() {
    final closed = _book!.isClosed;
    final progress =
        _channels.isEmpty ? 0.0 : _verifiedCount / _channels.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('收支核对单',
                  style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w600,
                      color: LedgerColors.of(context).red)),
              Text('共 ${_gifts.length} 笔往来',
                  style: TextStyle(
                      fontSize: 13,
                      color: LedgerColors.of(context).muted,
                      fontFeatures: ledgerTabularFigures)),
            ]),
        const SizedBox(height: 10),
        PrivacyAwareText(_book!.name,
            mask: '活动簿',
            style: TextStyle(
                fontSize: 23,
                height: 1.35,
                color: LedgerColors.of(context).ink,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(closed ? '已封账 · 记录已锁定' : '核对各渠道的实收实付，再为这份礼簿封账。',
            style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: LedgerColors.of(context).muted)),
        if (_channels.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
                child: Text(closed ? '记录已归档' : '核对进度',
                    style: TextStyle(
                        fontSize: 13, color: LedgerColors.of(context).muted))),
            Text(
                closed
                    ? '${_channels.length} 项渠道'
                    : '已核对 $_verifiedCount / ${_channels.length}',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: closed || _canClose
                        ? LedgerColors.of(context).green
                        : LedgerColors.of(context).ink,
                    fontFeatures: ledgerTabularFigures)),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: closed ? 1 : progress,
                minHeight: 4,
                backgroundColor: LedgerColors.of(context).line,
                color: closed || _canClose
                    ? LedgerColors.of(context).green
                    : LedgerColors.of(context).red,
                semanticsLabel: '渠道核对进度',
                semanticsValue: closed
                    ? '已封账'
                    : '$_verifiedCount 项已核对，共 ${_channels.length} 项',
              )),
        ],
      ]),
    );
  }
}

class _ChannelRecords extends StatefulWidget {
  const _ChannelRecords(
      {required this.channel,
      required this.records,
      required this.contacts,
      required this.readOnly,
      required this.service});
  final ReconciliationChannel channel;
  final List<Gift> records;
  final Map<int, Guest> contacts;
  final bool readOnly;
  final LedgerService service;
  @override
  State<_ChannelRecords> createState() => _ChannelRecordsState();
}

class _ChannelRecordsState extends State<_ChannelRecords> {
  bool _saving = false;
  String? _error;

  Future<void> _change(Gift gift, String method) async {
    if (_saving || widget.readOnly || !SecurityService().isUnlocked.value) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveGiftPayment(gift.id!, method);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = '修改未完成，请检查活动是否已封账';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: Column(children: [
            const LedgerSheetHandle(),
            ListTile(
              title: Text(
                '${widget.channel.label} · ${widget.channel.isReceived ? '收礼' : '送礼'}渠道记录',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.colors(context).textPrimary),
              ),
              subtitle: Text(
                  widget.readOnly ? '活动已封账，记录仅供查看' : '修改渠道后，核对结果会重新计算',
                  style: TextStyle(color: LedgerColors.of(context).muted)),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LedgerNoticeBanner(
                    message: _error!, tone: LedgerNoticeTone.error),
              ),
            Expanded(
                child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: widget.records.length,
                    itemBuilder: (_, index) {
                      final gift = widget.records[index];
                      final isFirst = index == 0;
                      final isLast = index == widget.records.length - 1;
                      final methodLabel =
                          PaymentMethods.labels[gift.paymentMethod] ?? '未分类';
                      return Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: AppTheme.colors(context).surface,
                          borderRadius: BorderRadius.vertical(
                            top: isFirst
                                ? const Radius.circular(16)
                                : Radius.zero,
                            bottom: isLast
                                ? const Radius.circular(16)
                                : Radius.zero,
                          ),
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
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              title: PrivacyAwareText(
                                  '${widget.contacts[gift.guestId]?.name ?? '未知联系人'} · ¥ ${gift.amount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color:
                                          AppTheme.colors(context).textPrimary,
                                      fontFeatures: ledgerTabularFigures)),
                              subtitle: PrivacyAwareText(
                                  '${gift.date.year}/${gift.date.month}/${gift.date.day} · ${gift.eventType}',
                                  style: TextStyle(
                                      color: AppTheme.colors(context)
                                          .textSecondary,
                                      fontFeatures: ledgerTabularFigures)),
                              trailing: widget.readOnly
                                  ? Icon(Icons.lock_outline,
                                      color: AppTheme.colors(context)
                                          .textSecondary)
                                  : AppMenuButton<String>(
                                      enabled: !_saving,
                                      tooltip: '修改渠道',
                                      onSelected: (method) =>
                                          _change(gift, method),
                                      itemBuilder: (_) => [
                                        for (final entry
                                            in PaymentMethods.labels.entries)
                                          PopupMenuItem(
                                              value: entry.key,
                                              child: Text(entry.value))
                                      ],
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: AppTheme.colors(context)
                                              .background,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: AppTheme.colors(context)
                                                  .border),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(methodLabel,
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        AppTheme.colors(context)
                                                            .textPrimary)),
                                            const SizedBox(width: 2),
                                            Icon(
                                                Icons
                                                    .keyboard_arrow_down_rounded,
                                                size: 16,
                                                color: AppTheme.colors(context)
                                                    .textSecondary),
                                          ],
                                        ),
                                      ),
                                    ),
                            ),
                            if (!isLast)
                              Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                                color: AppTheme.colors(context).border,
                              ),
                          ],
                        ),
                      );
                    })),
          ]),
        ),
      );
}
