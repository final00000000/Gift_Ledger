import 'package:flutter/material.dart';

import '../../models/gift.dart';
import '../../screens/record_attachments_screen.dart';
import '../../services/security_service.dart';
import '../../utils/security_unlock.dart';

/// 所有记录详情共用的凭证入口；打开后重新读取记录及封账状态。
class RecordAttachmentEntry extends StatelessWidget {
  const RecordAttachmentEntry({super.key, required this.gift});
  final Gift gift;

  @override
  Widget build(BuildContext context) {
    if (gift.id == null) return const SizedBox.shrink();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.receipt_long_outlined),
      title: const Text('凭证附件'),
      subtitle: const Text('转账截图、礼簿照片与这笔记录放在一起'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () async {
        if (!await SecurityService().ensureUnlocked(context) ||
            !context.mounted) {
          return;
        }
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => RecordAttachmentsScreen(
            giftId: gift.id!,
          ),
        ));
      },
    );
  }
}
