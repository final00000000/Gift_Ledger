import 'dart:async';

import 'package:flutter/material.dart';
import '../models/guest.dart';
import '../services/ledger/ledger_service.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../utils/security_unlock.dart';
import '../widgets/contacts/contact_components.dart';
import '../widgets/contacts/contact_editor.dart';
import '../widgets/ledger/ledger_primitives.dart';
import '../widgets/ledger/ledger_design.dart';
import '../widgets/privacy/privacy_search_field.dart';
import 'contact_detail_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key, this.service});
  final LedgerService? service;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  late final _service = widget.service ?? LedgerService();
  final _search = TextEditingController();
  ContactSearchIndex _index = ContactSearchIndex([]);
  List<Guest> _visible = [];
  Map<String, int> _nameCounts = {};
  Timer? _debounce;
  bool _loading = true;
  String? _error;
  int _count = 0;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _search.addListener(_queueSearch);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _queueSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _visible = _index.search(_search.text));
    });
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    try {
      final contacts = await _service.loadContacts();
      if (!mounted || version != _loadVersion) return;
      final counts = <String, int>{};
      for (final contact in contacts) {
        counts.update(contact.name, (count) => count + 1, ifAbsent: () => 1);
      }
      setState(() {
        _index = ContactSearchIndex(contacts);
        _visible = _index.search(_search.text);
        _count = contacts.length;
        _nameCounts = counts;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted && version == _loadVersion) {
        setState(() {
          _loading = false;
          _error = '联系人暂时未能载入，请重试。';
        });
      }
    }
  }

  Future<void> _create() async {
    if (!await SecurityService().ensureUnlocked(context) || !mounted) return;
    final created = await showContactEditor(context, service: _service);
    if (created != null) await _load();
  }

  Future<void> _open(Guest contact) async {
    if (!await SecurityService().ensureUnlocked(context) || !mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) =>
                ContactDetailScreen(contact: contact, service: _service)));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final duplicateCount =
        _nameCounts.values.where((count) => count > 1).length;
    return Scaffold(
      backgroundColor: context.ledgerColors.paper,
      appBar: AppBar(
          title: const Text('联系人'),
          backgroundColor: context.ledgerColors.paper,
          actions: [
            TextButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add_rounded),
                label: const Text('新增'))
          ]),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ContactSection(
                              child: PrivacySearchField(
                                  controller: _search,
                                  hasQuery: _search.text.isNotEmpty)),
                          const SizedBox(height: 10),
                          Text('姓名、别名或熟悉的称呼，都能找到。',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: context.ledgerColors.muted,
                                  height: 1.5)),
                          const SizedBox(height: 26),
                          LedgerSectionHeading(
                            title: _search.text.isEmpty ? '亲友名册' : '查找结果',
                            trailing: Text(
                                '${_search.text.isEmpty ? _count : _visible.length} 位',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: context.ledgerColors.muted,
                                    fontFeatures: ledgerTabularFigures)),
                          ),
                          if (duplicateCount > 0) ...[
                            const SizedBox(height: 8),
                            Text('$duplicateCount 组同名联系人 · 请留意身份编号',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: context.ledgerColors.muted,
                                    height: 1.5)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_loading)
                    const SliverToBoxAdapter(
                        child: Padding(
                            padding: EdgeInsets.all(48),
                            child: Center(child: CircularProgressIndicator())))
                  else if (_error != null)
                    SliverToBoxAdapter(
                        child: ContactEmptyState(
                            title: '暂时未能载入',
                            description: _error!,
                            action: OutlinedButton(
                                onPressed: _load,
                                style: OutlinedButton.styleFrom(
                                    shape: ledgerButtonShape),
                                child: const Text('重试'))))
                  else if (_visible.isEmpty)
                    SliverToBoxAdapter(
                        child: ContactEmptyState(
                            title: _count == 0 ? '从熟悉的一个人开始' : '没有找到这位联系人',
                            description: _count == 0
                                ? '记下姓名和称呼，把每次往来留在同一份档案。'
                                : '试试姓名或别名，也可以为同名的人建立独立档案。',
                            action: OutlinedButton(
                                onPressed: _create,
                                style: OutlinedButton.styleFrom(
                                    shape: ledgerButtonShape),
                                child: const Text('新增联系人'))))
                  else
                    SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        sliver: SliverList.builder(
                            itemCount: _visible.length,
                            itemBuilder: (context, index) {
                              final guest = _visible[index];
                              final isFirst = index == 0;
                              final isLast = index == _visible.length - 1;
                              final radius = BorderRadius.vertical(
                                top: isFirst
                                    ? const Radius.circular(16)
                                    : Radius.zero,
                                bottom: isLast
                                    ? const Radius.circular(16)
                                    : Radius.zero,
                              );
                              return Container(
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: context.ledgerColors.surface,
                                  borderRadius: radius,
                                  border: Border(
                                    left: BorderSide(
                                        color: context.ledgerColors.line),
                                    right: BorderSide(
                                        color: context.ledgerColors.line),
                                    top: isFirst
                                        ? BorderSide(
                                            color: context.ledgerColors.line)
                                        : BorderSide.none,
                                    bottom: isLast
                                        ? BorderSide(
                                            color: context.ledgerColors.line)
                                        : BorderSide.none,
                                  ),
                                ),
                                child: Column(children: [
                                  ContactIdentityTile(
                                      contact: guest,
                                      duplicateName:
                                          (_nameCounts[guest.name] ?? 0) > 1,
                                      onTap: () => _open(guest)),
                                  if (!isLast)
                                    Divider(
                                      height: 1,
                                      indent: 64,
                                      endIndent: 16,
                                      color: context.ledgerColors.line,
                                    ),
                                ]),
                              );
                            })),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ])),
      )),
    );
  }
}
