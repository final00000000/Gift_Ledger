import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../privacy_aware_text.dart';

/// 保存确认中的敏感值随隐私状态更新。
class RecordConfirmationRow extends StatelessWidget {
  const RecordConfirmationRow(this.label, this.value,
      {super.key, this.isHighlight = false});

  final String label;
  final String value;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: context.ledgerColors.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: PrivacyAwareText(
            value,
            textAlign: TextAlign.end,
            maxLines: isHighlight ? 1 : 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isHighlight
                  ? context.ledgerColors.red
                  : context.ledgerColors.ink,
              fontWeight: isHighlight ? FontWeight.w900 : FontWeight.w700,
              fontSize: isHighlight ? 24 : 16,
            ),
          ),
        ),
      ],
    );
  }
}
