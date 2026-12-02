import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/event_book.dart';
import '../theme/app_theme.dart';
import 'privacy_aware_text.dart';

/// 轻量礼簿封面，封账状态与防窥状态分别表达。
class EventBookCard extends StatelessWidget {
  const EventBookCard({
    super.key,
    required this.eventBook,
    this.giftCount = 0,
    this.onTap,
    this.onLongPress,
    this.onEdit,
    this.onDelete,
  });

  final EventBook eventBook;
  final int giftCount;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFFECE5DC)),
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: eventBook.isClosed ? null : onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8EBE8),
                  borderRadius: BorderRadius.circular(10),
                  border: const Border(
                      left: BorderSide(color: AppTheme.primaryColor, width: 3)),
                ),
                child: Icon(
                    eventBook.isClosed ? Icons.lock_outline : Icons.menu_book,
                    color: AppTheme.primaryColor,
                    size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    PrivacyAwareText(eventBook.name,
                        mask: '活动簿',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 10, runSpacing: 6, children: [
                      PrivacyAwareText(eventBook.type,
                          mask: '事由',
                          style: const TextStyle(
                              color: AppTheme.accentTextColor, fontSize: 12)),
                      Text(DateFormat('yyyy.MM.dd').format(eventBook.date),
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12)),
                      Text('$giftCount 笔',
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12)),
                    ]),
                    if (eventBook.note?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 8),
                      PrivacyAwareText(eventBook.note!,
                          mask: '备注已隐藏',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 13)),
                    ],
                    if (eventBook.isClosed) ...[
                      const SizedBox(height: 8),
                      const Text('已封账',
                          style: TextStyle(
                              color: Color(0xFF386748),
                              fontWeight: FontWeight.w600,
                              fontSize: 12)),
                    ],
                  ])),
              if (!eventBook.isClosed && (onEdit != null || onDelete != null))
                AppMenuButton<String>(
                  tooltip: '活动簿操作',
                  onSelected: (value) =>
                      value == 'edit' ? onEdit?.call() : onDelete?.call(),
                  itemBuilder: (_) => [
                    if (onEdit != null)
                      const PopupMenuItem(value: 'edit', child: Text('编辑活动簿')),
                    if (onDelete != null)
                      const PopupMenuItem(
                          value: 'delete', child: Text('删除活动簿')),
                  ],
                )
              else
                const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Icon(Icons.chevron_right,
                        color: AppTheme.textSecondary)),
            ]),
          ),
        ),
      ),
    );
  }
}
