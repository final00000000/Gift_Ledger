import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../privacy_aware_text.dart';

/// 详情弹窗的统一信息行，敏感内容在重新锁定时立即遮挡。
class PrivacyDetailRow extends StatelessWidget {
  const PrivacyDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.sensitive = false,
  });

  final String label;
  final String value;
  final bool sensitive;

  @override
  Widget build(BuildContext context) {
    final valueStyle = TextStyle(
      color: AppTheme.colors(context).textPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w500,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: TextStyle(
                color: AppTheme.colors(context).textSecondary,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: sensitive
                ? PrivacyAwareText(value, style: valueStyle)
                : Text(value, style: valueStyle),
          ),
        ],
      ),
    );
  }
}
