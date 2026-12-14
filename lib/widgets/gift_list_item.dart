import '../utils/money_format.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import 'gift_note_preview.dart';
import 'ledger/ledger_primitives.dart';
import 'privacy_aware_text.dart';

class GiftListItem extends StatelessWidget {
  final Gift gift;
  final Guest? guest;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const GiftListItem({
    super.key,
    required this.gift,
    this.guest,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MM月dd日');

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingS,
        vertical: AppTheme.spacingXS,
      ),
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        elevation: 0,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            border: Border.all(
                color: AppTheme.colors(context).border), // Visibility Border
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).shadowColor.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            child: Container(
              padding: const EdgeInsets.all(AppTheme.spacingM),
              child: Row(
                children: [
                  // 图标
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: gift.isReceived
                            ? [
                                AppTheme.colors(context)
                                    .primary
                                    .withValues(alpha: 0.15),
                                AppTheme.colors(context)
                                    .primary
                                    .withValues(alpha: 0.05),
                              ]
                            : [
                                AppTheme.colors(context)
                                    .accent
                                    .withValues(alpha: 0.25),
                                AppTheme.colors(context)
                                    .accent
                                    .withValues(alpha: 0.10),
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                    ),
                    child: Icon(
                      _getEventIcon(gift.eventType),
                      color: gift.isReceived
                          ? AppTheme.colors(context).primary
                          : AppTheme.colors(context).accent,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppTheme.spacingM),
                  // 信息
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: PrivacyAwareText(
                                guest?.name ?? '未知',
                                mask: '联系人',
                                style: Theme.of(context).textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppTheme.spacingS),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppTheme.spacingS,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: PrivacyAwareText(
                                  gift.eventType,
                                  mask: '事由',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.color,
                                        fontSize: 11,
                                      ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTheme.spacingXS),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: gift.isReceived
                                    ? AppTheme.colors(context)
                                        .primary
                                        .withValues(alpha: 0.12)
                                    : AppTheme.colors(context)
                                        .accent
                                        .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                gift.isReceived ? "收礼" : "送礼",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: gift.isReceived
                                      ? AppTheme.colors(context).primary
                                      : AppTheme.colors(context).accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${dateFormat.format(gift.date)} (${LunarUtils.getLunarDateString(gift.date)})',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.color
                                          ?.withValues(alpha: 0.7),
                                    ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (gift.attachmentIds.isNotEmpty)
                              ValueListenableBuilder<bool>(
                                valueListenable: SecurityService().isUnlocked,
                                builder: (context, isUnlocked, _) {
                                  if (!isUnlocked) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color:
                                            AppTheme.colors(context).background,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                            color: AppTheme.colors(context)
                                                .border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.receipt_long_outlined,
                                            size: 11,
                                            color: AppTheme.colors(context)
                                                .textSecondary,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${gift.attachmentIds.length}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.colors(context)
                                                  .textSecondary,
                                              fontFeatures:
                                                  ledgerTabularFigures,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                          ],
                        ),
                        GiftNotePreview(
                          note: gift.note,
                          maxLines: 1,
                          fontSize: 11,
                          topSpacing: AppTheme.spacingXS,
                        ),
                      ],
                    ),
                  ),
                  // 金额
                  PrivacyAwareText(
                    '${gift.isReceived ? "+" : "-"}¥${formatMoney(gift.amount)}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: gift.isReceived
                              ? AppTheme.colors(context).primary
                              : AppTheme.colors(context).accent,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _getEventIcon(String eventType) {
    switch (eventType) {
      case '婚礼':
        return Icons.favorite_rounded;
      case '满月':
        return Icons.child_care_rounded;
      case '乔迁':
        return Icons.home_rounded;
      case '生日':
        return Icons.cake_rounded;
      case '丧事':
        return Icons.local_florist_rounded;
      case '过年':
        return Icons.celebration_rounded;
      default:
        return Icons.card_giftcard_rounded;
    }
  }
}
