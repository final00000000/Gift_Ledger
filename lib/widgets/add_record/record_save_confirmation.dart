import 'package:flutter/material.dart';

import '../../models/ledger/model_values.dart';
import '../../services/security_service.dart';
import '../../theme/app_theme.dart';
import '../privacy/privacy_guard.dart';
import 'record_confirmation_row.dart';

Future<bool?> showRecordSaveConfirmation(
  BuildContext context, {
  required String amount,
  required String name,
  required String relationship,
  required String date,
  required bool isReceived,
  required String paymentMethod,
  String? note,
  String? linkedRecord,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.backgroundColor,
    builder: (context) => PrivacyGuard(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('确认保存记录',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(height: 24),
              RecordConfirmationRow('金额', '¥ $amount', isHighlight: true),
              const Divider(height: 32),
              RecordConfirmationRow('类型', isReceived ? '收礼' : '送礼'),
              const SizedBox(height: 16),
              RecordConfirmationRow('对象', '$name ($relationship)'),
              const SizedBox(height: 16),
              RecordConfirmationRow(
                  '渠道', PaymentMethods.labels[paymentMethod] ?? '未分类'),
              const SizedBox(height: 16),
              RecordConfirmationRow('日期', date),
              if (linkedRecord != null) ...[
                const SizedBox(height: 16),
                RecordConfirmationRow('关联往来', linkedRecord),
              ],
              if (note != null) ...[
                const SizedBox(height: 16),
                RecordConfirmationRow('备注', note),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  if (SecurityService().isUnlocked.value)
                    Navigator.pop(context, true);
                },
                child: const Text('确认写入'),
              ),
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('返回修改')),
            ],
          ),
        ),
      ),
    ),
  );
}
