import 'package:flutter/material.dart';

import '../../models/guest.dart';
import '../../models/ledger/model_values.dart';
import '../../theme/app_theme.dart';
import '../ledger/ledger_primitives.dart';
import '../privacy/privacy_guard.dart';
import '../privacy_aware_text.dart';

/// 明确选择同名联系人；取消返回 null，新建使用本次稳定标识。
Future<Guest?> chooseContactIdentity(
  BuildContext context, {
  required String name,
  required List<Guest> candidates,
  String relationship = RelationshipTypes.friend,
  String title = '这笔记给谁？',
}) {
  return showModalBottomSheet<Guest>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => PrivacyGuard(
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LedgerSheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                child: Text(title,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.colors(context).textPrimary)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text('姓名相同不一定是同一个人，请核对关系与备注。',
                    style: TextStyle(
                        color: AppTheme.colors(context).textSecondary)),
              ),
              Flexible(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shrinkWrap: true,
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final contact = candidates[index];
                    final isFirst = index == 0;
                    final isLast = index == candidates.length - 1;
                    return Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.colors(context).surface,
                        borderRadius: BorderRadius.vertical(
                          top:
                              isFirst ? const Radius.circular(16) : Radius.zero,
                          bottom:
                              isLast ? const Radius.circular(16) : Radius.zero,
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
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppTheme.colors(context)
                                    .primary
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.person_outline_rounded,
                                  color: AppTheme.colors(context).primary,
                                  size: 20),
                            ),
                            title: PrivacyAwareText(contact.name,
                                mask: '联系人',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color:
                                        AppTheme.colors(context).textPrimary)),
                            subtitle: PrivacyAwareText(
                                contactIdentityDescription(contact),
                                style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.colors(context)
                                        .textSecondary)),
                            trailing: Icon(Icons.chevron_right_rounded,
                                color: AppTheme.colors(context).textSecondary),
                            onTap: () => Navigator.pop(context, contact),
                          ),
                          if (!isLast)
                            Divider(
                              height: 1,
                              indent: 72,
                              endIndent: 16,
                              color: AppTheme.colors(context).border,
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('同名，新增另一个人'),
                  style: OutlinedButton.styleFrom(
                    padding: ledgerButtonPadding,
                    shape: ledgerButtonShape,
                  ),
                  onPressed: () => Navigator.pop(
                    context,
                    Guest(
                        name: name,
                        relationship: relationship,
                        stableId: newStableId()),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String contactIdentityDescription(Guest guest) => [
      guest.relationship,
      if (guest.aliases.isNotEmpty) guest.aliases.join(' / '),
      if (guest.note?.trim().isNotEmpty ?? false) guest.note!.trim(),
      if (guest.phone?.trim().isNotEmpty ?? false) guest.phone!.trim(),
      if (guest.id != null) '编号 ${guest.id}',
    ].join(' · ');
