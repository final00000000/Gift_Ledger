import 'package:flutter/material.dart';

import '../../models/guest.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_primitives.dart';
import '../ledger/ledger_design.dart';
import '../privacy_aware_text.dart';

/// 姓名和别名只用于搜索，身份始终由联系人 ID 决定。
class ContactSearchIndex {
  ContactSearchIndex(List<Guest> contacts)
      : _entries = contacts
            .map((guest) =>
                (guest, [guest.name, ...guest.aliases].join(' ').toLowerCase()))
            .toList(growable: false);

  final List<(Guest, String)> _entries;

  List<Guest> search(String query) {
    final normalized = query.trim().toLowerCase();
    return _entries
        .where((entry) => normalized.isEmpty || entry.$2.contains(normalized))
        .map((entry) => entry.$1)
        .toList(growable: false);
  }
}

class ContactIdentityTile extends StatelessWidget {
  const ContactIdentityTile({
    super.key,
    required this.contact,
    required this.onTap,
    this.duplicateName = false,
  });

  final Guest contact;
  final VoidCallback onTap;
  final bool duplicateName;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 12, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                    color: LedgerColors.of(context).inset,
                    shape: BoxShape.circle),
                child: Icon(Icons.person_outline_rounded,
                    color: LedgerColors.of(context).muted, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PrivacyAwareText(contact.name,
                      mask: '联系人',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 16,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: LedgerColors.of(context).ink)),
                  const SizedBox(height: 5),
                  PrivacyAwareText(
                      duplicateName
                          ? '${contact.relationship} · 同名 · 编号 ${contact.id}'
                          : contact.relationship,
                      mask: '身份信息已隐藏',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: LedgerColors.of(context).muted,
                          fontFeatures: ledgerTabularFigures)),
                  if (contact.aliases.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    PrivacyAwareText('也叫 ${contact.aliases.join("、")}',
                        mask: '别名已隐藏',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: LedgerColors.of(context).muted)),
                  ],
                  if (contact.note?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    PrivacyAwareText(contact.note!.trim(),
                        mask: '备注已隐藏',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: LedgerColors.of(context).muted)),
                  ],
                ],
              )),
              const SizedBox(width: 6),
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Icon(Icons.chevron_right_rounded,
                      color: LedgerColors.of(context).muted, size: 20)),
            ]),
          ),
        ),
      );
}

class ContactSection extends StatelessWidget {
  const ContactSection({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: LedgerColors.of(context).surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: LedgerColors.of(context).line),
        ),
        child: child,
      );
}

class ContactEmptyState extends StatelessWidget {
  const ContactEmptyState(
      {super.key, required this.title, required this.description, this.action});
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.colors(context).primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.people_outline_rounded,
                size: 28, color: AppTheme.colors(context).primary),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.colors(context).textPrimary)),
          const SizedBox(height: 8),
          Text(description,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppTheme.colors(context).textSecondary, height: 1.5)),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ]),
      );
}

String contactError(Object error) {
  final message = error
      .toString()
      .replaceFirst(RegExp(r'^(Exception|StateError|Bad state):\s*'), '');
  if (message.contains('封账') ||
      message.contains('closed') ||
      message.contains('locked')) {
    return '该联系人关联了已封账活动，请先在活动簿中重新开启后再整理。';
  }
  return '操作未完成，请重试。账目不会因本次操作被清空。';
}
