import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';

import '../widgets/app_refresh.dart';
import 'package:intl/intl.dart';

import '../models/gift.dart';
import '../models/guest.dart';
import '../services/ledger/ledger_service.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import '../widgets/contacts/contact_components.dart';
import '../widgets/contacts/contact_editor.dart';
import '../widgets/contacts/contact_merge_page.dart';
import '../widgets/ledger/ledger_primitives.dart';
import '../widgets/contacts/contact_profile_sections.dart';
import '../widgets/ledger/ledger_design.dart';
import 'add_record_screen.dart';
import 'record_attachments_screen.dart';

class ContactDetailScreen extends StatefulWidget {
  const ContactDetailScreen({super.key, required this.contact, this.service});
  final Guest contact;
  final LedgerService? service;

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  late final _service = widget.service ?? const LedgerService();
  late Guest _contact = widget.contact;
  List<Gift> _gifts = [];
  int _received = 0;
  int _sent = 0;
  bool _loading = true;
  bool _hasLoadedOnce = false;
  String? _error;
  int _loadVersion = 0;
  final _dateFormat = DateFormat('yyyy.MM.dd');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool throwOnError = false}) async {
    if (!mounted) return;
    final version = ++_loadVersion;
    final contactId = _contact.id!;
    try {
      final gifts = await _service.loadGiftsByGuest(contactId);
      if (!mounted || version != _loadVersion || contactId != _contact.id) {
        return;
      }
      var received = 0;
      var sent = 0;
      for (final gift in gifts) {
        if (!gift.amount.isFinite) continue;
        if (gift.isReceived) {
          received += (gift.amount * 100).round();
        } else {
          sent += (gift.amount * 100).round();
        }
      }
      setState(() {
        _gifts = gifts;
        _received = received;
        _sent = sent;
        _loading = false;
        _hasLoadedOnce = true;
        _error = null;
      });
    } catch (_) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _loading = false;
        // 刷新失败保留已展示的档案，首次载入失败才显示整页错误。
        if (!_hasLoadedOnce) _error = '往来记录暂时未能载入，请重试。';
      });
      if (throwOnError) rethrow;
    }
  }

  Future<void> _edit() async {
    if (!await SecurityService().ensureUnlocked(context) || !mounted) return;
    final updated =
        await showContactEditor(context, service: _service, contact: _contact);
    if (updated != null && mounted) setState(() => _contact = updated);
  }

  Future<void> _merge() async {
    if (!await SecurityService().ensureUnlocked(context) || !mounted) return;
    final merged = await Navigator.push<Guest>(
        context,
        MaterialPageRoute(
            builder: (_) =>
                ContactMergePage(source: _contact, service: _service)));
    if (merged == null || !mounted) return;
    setState(() => _contact = merged);
    await _load();
  }

  Future<void> _add() async {
    if (!await SecurityService().ensureUnlocked(context) || !mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => AddRecordScreen(
                  prefillGuestId: _contact.id,
                  prefillGuestName: _contact.name,
                )));
    await _load();
  }

  Future<void> _openAttachments(Gift gift) async {
    if (gift.id == null ||
        !await SecurityService().ensureUnlocked(context) ||
        !mounted) {
      return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) =>
                RecordAttachmentsScreen(giftId: gift.id!, service: _service)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: LedgerColors.of(context).paper,
        appBar: AppBar(
          title: const Text('往来档案'),
          backgroundColor: LedgerColors.of(context).paper,
          actions: [
            AppMenuButton<String>(
              tooltip: '整理联系人',
              onSelected: (value) => value == 'edit' ? _edit() : _merge(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('编辑资料')),
                PopupMenuItem(value: 'merge', child: Text('合并重复联系人')),
              ],
            ),
          ],
        ),
        bottomNavigationBar: LedgerBottomBar(
          child: FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded),
            label: const Text('为这位联系人记一笔'),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: AppRefresh(
              onRefresh: () => _load(throwOnError: true),
              child: CustomScrollView(
                physics: AppRefresh.physics,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                      child: ContactIdentityPanel(contact: _contact),
                    ),
                  ),
                  if (_loading)
                    const SliverToBoxAdapter(
                      child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator())),
                    )
                  else if (_error != null)
                    SliverToBoxAdapter(
                      child: ContactEmptyState(
                        title: '暂时未能载入',
                        description: _error!,
                        action: OutlinedButton(
                            onPressed: _load,
                            style: OutlinedButton.styleFrom(
                                shape: ledgerButtonShape),
                            child: const Text('重试')),
                      ),
                    )
                  else ...[
                    if (_gifts.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                          child: ContactBalanceSummary(
                              received: _received, sent: _sent),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: LedgerSectionHeading(
                          title: '每一次往来',
                          trailing: Text('${_gifts.length} 笔',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: LedgerColors.of(context).muted,
                                  fontFeatures: ledgerTabularFigures)),
                        ),
                      ),
                    ),
                    if (_gifts.isEmpty)
                      const SliverToBoxAdapter(
                          child: ContactEmptyState(
                        title: '这份档案，等第一笔往来',
                        description: '收过的心意、送出的祝福，都可以从这里记起。',
                      ))
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        sliver: SliverList.builder(
                          itemCount: _gifts.length,
                          itemBuilder: (_, index) => ContactHistoryRow(
                            gift: _gifts[index],
                            date: _dateFormat.format(_gifts[index].date),
                            isLast: index == _gifts.length - 1,
                            onAttachments: _gifts[index].id == null
                                ? null
                                : () => _openAttachments(_gifts[index]),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}
