part of '../../screens/record_list_screen.dart';

/// 已有详情和编辑操作独立组织，列表刷新不重建或丢失弹层状态。
extension _RecordListDetails on _RecordListScreenState {
  void _showGiftDetail(Gift gift, Guest? guest) {
    final guestName = guest?.name ?? '未知联系人';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final itemColor = gift.isReceived
            ? AppTheme.colors(context).primary
            : AppTheme.colors(context).accent;
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.colors(context).surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 拖动条
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: AppTheme.colors(context).border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // 标题
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: itemColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      gift.isReceived
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                      color: itemColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PrivacyAwareText(
                          guestName,
                          mask: '联系人',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.colors(context).textPrimary,
                          ),
                        ),
                        PrivacyAwareText(
                          guest?.relationship ?? '',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppTheme.colors(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 16),
              // 详情信息
              _buildDetailRow('类型', gift.isReceived ? '收礼' : '送礼'),
              _buildDetailRow('事由', gift.eventType),
              _buildDetailRow('金额', '¥${formatMoney(gift.amount)}'),
              _buildDetailRow(
                  '日期', DateFormat('yyyy年MM月dd日').format(gift.date)),
              _buildDetailRow('农历', LunarUtils.getFullLunarString(gift.date)),
              if (gift.note != null && gift.note!.isNotEmpty)
                _buildDetailRow('备注', gift.note!),
              RecordAttachmentEntry(gift: gift),
              const SizedBox(height: 24),
              // 操作按钮
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        if (!await _verifySecurityLock()) return;
                        if (!mounted) return;
                        navigator.pop();
                        final result = await navigator.push(
                          MaterialPageRoute(
                            builder: (context) => AddRecordScreen(
                                editingGift: gift, editingGuest: guest),
                          ),
                        );
                        if (result == true) {
                          _loadData();
                        }
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('编辑'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        if (!await _verifySecurityLock()) return;
                        if (!mounted) return;
                        navigator.pop();
                        _confirmDelete(gift, guestName);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('删除'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.colors(context).error,
                        foregroundColor: Theme.of(context).colorScheme.onError,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return PrivacyDetailRow(
      label: label,
      value: value,
      sensitive: label == '金额' || label == '备注' || label == '事由',
    );
  }
}
