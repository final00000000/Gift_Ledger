import 'package:flutter/material.dart';

import '../../models/guest.dart';
import '../privacy/privacy_guard.dart';
import '../privacy_aware_text.dart';

Future<Guest?> pickPasteContact(
    BuildContext context, String name, List<Guest> candidates,
    {int? lineNumber, int? amountCents}) {
  return showModalBottomSheet<Guest>(
    context: context,
    isScrollControlled: true,
    builder: (context) => PrivacyGuard(
      child: SafeArea(
          child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              title: Text(
                  lineNumber == null ? '确认联系人身份' : '第 $lineNumber 行 · 确认身份'),
              subtitle: PrivacyAwareText(
                  amountCents == null
                      ? '同名不代表同一个人，请选择本次名单对应的对象'
                      : '$name · ¥ ${(amountCents / 100).toStringAsFixed(2)}\n同名不代表同一个人，请明确选择',
                  mask: '金额和姓名已隐藏')),
          Flexible(
              child: ListView(shrinkWrap: true, children: [
            for (final guest in candidates)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: PrivacyAwareText(guest.name, mask: '联系人'),
                subtitle: PrivacyAwareText(
                    [
                      guest.relationship,
                      if (guest.aliases.isNotEmpty) guest.aliases.join('、'),
                      if (guest.note?.isNotEmpty ?? false) guest.note!,
                      guest.id == null ? '本次新增' : '编号 ${guest.id}',
                    ].join(' · '),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(context, guest),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.person_add_alt_1),
              title: const Text('同名，新增另一个人'),
              subtitle: PrivacyAwareText(name, mask: '联系人'),
              onTap: () => Navigator.pop(context,
                  Guest(name: name, relationship: RelationshipTypes.other)),
            ),
          ])),
        ]),
      )),
    ),
  );
}
