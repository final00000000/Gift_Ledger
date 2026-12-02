import 'package:gift_ledger/widgets/app_dialog.dart';
import '../utils/money_format.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import 'gift_note_preview.dart';
import 'privacy_aware_text.dart';
import 'slidable/unified_slidable_pane.dart';

/// 时间轴列表项组件
/// 左侧时间线 + 右侧卡片设计
class TimelineListItem extends StatefulWidget {
  final Gift gift;
  final Guest? guest;
  final bool isFirst;
  final bool isLast;
  final bool showDateHeader;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final int index;
  final Duration animationDelay;
  final bool enableAnimations;

  const TimelineListItem({
    super.key,
    required this.gift,
    this.guest,
    this.isFirst = false,
    this.isLast = false,
    this.showDateHeader = false,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.index = 0,
    this.animationDelay = Duration.zero,
    this.enableAnimations = true,
  });

  @override
  State<TimelineListItem> createState() => _TimelineListItemState();
}

class _TimelineListItemState extends State<TimelineListItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _opacityAnimation;
  Timer? _animationTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    _slideAnimation = Tween<double>(begin: 30, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    if (!widget.enableAnimations) {
      _controller.value = 1;
    } else {
      // 禁用动画时不排队定时器，滚出列表后也及时取消。
      _animationTimer = Timer(
        widget.animationDelay + Duration(milliseconds: widget.index * 80),
        () {
          if (mounted) _controller.forward();
        },
      );
    }
  }

  @override
  void dispose() {
    _animationTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enableAnimations) {
      return _buildContent();
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_slideAnimation.value, 0),
          child: Opacity(
            opacity: _opacityAnimation.value,
            child: child,
          ),
        );
      },
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    final itemColor = widget.gift.isReceived
        ? context.ledgerColors.red
        : context.ledgerColors.gold;

    // 用 Slidable 替代 Dismissible：避免可“划到最外面/整行飞走”的体验，同时可控地展示编辑/删除动作。
    final card = _buildCard(itemColor);

    // 用 Stack 绘制左侧时间线，避免 IntrinsicHeight 触发双倍布局计算。
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(
          right: AppTheme.spacingM,
          bottom: AppTheme.spacingS,
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 60,
              child: _buildTimeline(itemColor),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 60),
              child: ValueListenableBuilder<bool>(
                valueListenable: SecurityService().isUnlocked,
                builder: (context, isUnlocked, _) {
                  return UnifiedSlidablePane(
                    enabled: isUnlocked,
                    actions: [
                      if (widget.onEdit != null)
                        UnifiedSlidableAction(
                          label: '编辑',
                          color: context.ledgerColors.inset,
                          foregroundColor: context.ledgerColors.ink,
                          onTap: () {
                            widget.onEdit?.call();
                          },
                        ),
                      if (widget.onDelete != null)
                        UnifiedSlidableAction(
                          label: '删除',
                          color: Theme.of(context).colorScheme.errorContainer,
                          foregroundColor:
                              Theme.of(context).colorScheme.onErrorContainer,
                          onTap: () async {
                            if (!SecurityService().isUnlocked.value) return;
                            final confirmed = await _showDeleteConfirmation();
                            if (confirmed) {
                              widget.onDelete?.call();
                            }
                          },
                          fontWeight: FontWeight.w800,
                        ),
                    ],
                    child: card,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline(Color color) {
    return SizedBox(
      width: 60,
      child: Column(
        children: [
          // 上方连接线
          if (!widget.isFirst)
            Container(
              width: 2,
              height: 12,
              color: color.withValues(alpha: 0.2),
            )
          else
            const SizedBox(height: 12),
          // 时间点
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
          // 下方连接线
          Expanded(
            child: Container(
              width: 2,
              color: widget.isLast
                  ? Colors.transparent
                  : color.withValues(alpha: 0.2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(Color itemColor) {
    final dateFormat = DateFormat('MM月dd日');

    return Container(
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: itemColor.withValues(alpha: 0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: itemColor.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 日期头部（如果需要显示）
                if (widget.showDateHeader) ...[
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 14,
                        color: context.ledgerColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        dateFormat.format(widget.gift.date),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.ledgerColors.muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        LunarUtils.getLunarDateString(widget.gift.date),
                        style: TextStyle(
                          fontSize: 11,
                          color: context.ledgerColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                // 主要内容
                Row(
                  children: [
                    // 图标
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            itemColor.withValues(alpha: 0.15),
                            itemColor.withValues(alpha: 0.05),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _getEventIcon(widget.gift.eventType),
                        color: itemColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 信息
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: PrivacyAwareText(
                                  widget.guest?.name ?? '未知',
                                  mask: '联系人',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: context.ledgerColors.ink,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: itemColor.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  widget.gift.isReceived ? '收礼' : '送礼',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: itemColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: context.ledgerColors.inset,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: PrivacyAwareText(
                                  widget.gift.eventType,
                                  mask: '事由',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.ledgerColors.muted,
                                  ),
                                ),
                              ),
                              if (!widget.showDateHeader) ...[
                                const SizedBox(width: 8),
                                Text(
                                  dateFormat.format(widget.gift.date),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.ledgerColors.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          GiftNotePreview(
                            note: widget.gift.note,
                            maxLines: 1,
                            topSpacing: 6,
                          ),
                        ],
                      ),
                    ),
                    // 金额
                    PrivacyAwareText(
                      '${widget.gift.isReceived ? "+" : "-"}¥${formatMoney(widget.gift.amount)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: itemColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _showDeleteConfirmation() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('确认删除'),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              const Text('确定要删除这条记录吗？'),
              const SizedBox(height: 10),
              PrivacyAwareText(
                '${widget.guest?.name ?? "未知"} · ${widget.gift.eventType}',
                mask: '联系人 · 事由',
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('金额：'),
                  PrivacyAwareText('¥${formatMoney(widget.gift.amount)}'),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    return result ?? false;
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

/// 时间轴日期分组头部
class TimelineDateHeader extends StatelessWidget {
  final DateTime date;

  const TimelineDateHeader({
    super.key,
    required this.date,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('yyyy年MM月dd日');

    return Padding(
      padding: const EdgeInsets.only(
        left: 60,
        right: AppTheme.spacingM,
        top: AppTheme.spacingM,
        bottom: AppTheme.spacingS,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: context.ledgerColors.red.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 14,
                  color: context.ledgerColors.red,
                ),
                const SizedBox(width: 6),
                Text(
                  dateFormat.format(date),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.ledgerColors.red,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            LunarUtils.getLunarDateString(date),
            style: TextStyle(
              fontSize: 11,
              color: context.ledgerColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
