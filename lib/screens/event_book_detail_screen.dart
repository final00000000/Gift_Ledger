import 'package:gift_ledger/widgets/app_dialog.dart';
import '../utils/money_format.dart';
import 'package:flutter/material.dart';

import '../widgets/app_refresh.dart';
import 'package:intl/intl.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../services/storage_service.dart';
import '../services/event_book_detail_computation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/gift_list_item.dart';
import '../widgets/empty_state.dart';
import '../widgets/events/event_ledger_header.dart';
import '../widgets/ledger/ledger_design.dart';
import '../services/ledger/ledger_service.dart';
import '../widgets/ledger/entry_review_sheet.dart';
import '../services/ledger/paste_submission.dart';
import '../models/ledger/model_values.dart';
import '../widgets/events/paste_contact_picker.dart';
import '../widgets/attachments/record_attachment_entry.dart';
import 'event_reconciliation_screen.dart';
import 'paste_import_screen.dart';
import '../utils/lunar_utils.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import '../widgets/privacy_aware_text.dart';
import '../widgets/privacy/privacy_detail_row.dart';
import 'add_record_screen.dart';
import 'batch_add_screen.dart';

class EventBookDetailScreen extends StatefulWidget {
  final EventBook eventBook;
  final LedgerService? service;

  const EventBookDetailScreen(
      {super.key, required this.eventBook, this.service});

  @override
  State<EventBookDetailScreen> createState() => _EventBookDetailScreenState();
}

class _EventBookDetailScreenState extends State<EventBookDetailScreen> {
  final StorageService _db = StorageService();
  late final LedgerService _ledger = widget.service ?? const LedgerService();
  late EventBook _book = widget.eventBook;
  int _loadVersion = 0;
  final SecurityService _securityService = SecurityService();
  final EventBookDetailComputationService _computationService =
      const EventBookDetailComputationService();

  /// 验证安全锁，返回是否通过验证（统一入口）
  Future<bool> _verifySecurityLock() =>
      _securityService.ensureUnlocked(context);

  List<Gift> _gifts = [];
  Map<int, Guest> _guestMap = {};
  double _totalReceived = 0;
  double _totalSent = 0;
  bool _isLoading = true;
  bool _hasLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    // 监听 StorageService 变化，自动刷新数据
    _db.addListener(_onDataChanged);
    _loadData();
  }

  /// StorageService 数据变化时的回调
  void _onDataChanged() {
    if (mounted) {
      _loadData();
    }
  }

  @override
  void dispose() {
    _db.removeListener(_onDataChanged);
    super.dispose();
  }

  Future<void> _loadData({bool throwOnError = false}) async {
    if (!mounted) return;
    final version = ++_loadVersion;
    if (!throwOnError && !_hasLoadedOnce && !_isLoading) {
      setState(() => _isLoading = true);
    }
    try {
      final eventBookId = widget.eventBook.id;
      if (eventBookId == null) {
        if (mounted) {
          setState(() {
            _hasLoadedOnce = true;
            _isLoading = false;
          });
        }
        return;
      }

      // 并行加载所有数据，减少等待时间
      final results = await Future.wait([
        _ledger.loadBookGifts(eventBookId),
        _ledger.loadContacts(),
        _ledger.loadBook(eventBookId),
      ]);

      if (mounted && version == _loadVersion) {
        final gifts = results[0] as List<Gift>;
        final book = results[2] as EventBook?;
        if (book == null) throw StateError('活动簿已不存在');
        final snapshot = _computationService.buildSnapshot(
          gifts: gifts,
          guests: results[1] as List<Guest>,
          totalReceived: gifts.where((gift) => gift.isReceived).fold<int>(
                  0, (sum, gift) => sum + (gift.amount * 100).round()) /
              100,
          totalSent: gifts.where((gift) => !gift.isReceived).fold<int>(
                  0, (sum, gift) => sum + (gift.amount * 100).round()) /
              100,
        );

        setState(() {
          _book = book;
          _gifts = snapshot.gifts;
          _totalReceived = snapshot.totalReceived;
          _totalSent = snapshot.totalSent;
          _guestMap = snapshot.guestMap;
          _hasLoadedOnce = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      setState(() => _isLoading = false);
      if (throwOnError) rethrow;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('活动簿明细暂时未能载入，请下拉重试')),
      );
    }
  }

  Future<bool> _canEdit() async {
    if (!await _verifySecurityLock() || !mounted) return false;
    final current = await _ledger.loadBook(_book.id!);
    if (!mounted) return false;
    if (current == null || current.isClosed) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('活动已封账，请先在核账页面重新开启'),
      ));
      await _loadData();
      return false;
    }
    return true;
  }

  Future<void> _openReview() async {
    if (!await _verifySecurityLock() || !mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                EventReconciliationScreen(eventBook: _book, service: _ledger)));
    if (mounted) await _loadData();
  }

  Future<void> _showAddMenu() async {
    if (!await _canEdit() || !mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppTheme.colors(context).surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppTheme.colors(context).border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      AppTheme.colors(context).primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.add, color: AppTheme.colors(context).primary),
              ),
              title: const Text('单条录入'),
              subtitle: const Text('常规方式，详细记录'),
              onTap: () async {
                final navigator = Navigator.of(context);
                if (!await _canEdit()) return;
                if (!mounted) return;
                navigator.pop();
                final result = await navigator.push(
                  MaterialPageRoute(
                    builder: (context) => AddRecordScreen(
                        initialEventBookId: widget.eventBook.id),
                  ),
                );
                if (result == true) _loadData();
              },
            ),
            Divider(
                height: 1,
                indent: 72,
                endIndent: 16,
                color: AppTheme.colors(context).border),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      AppTheme.colors(context).warning.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.playlist_add,
                    color: AppTheme.colors(context).warning),
              ),
              title: const Text('连续录入'),
              subtitle: const Text('快速添加多条记录'),
              onTap: () async {
                final navigator = Navigator.of(context);
                if (!await _canEdit()) return;
                if (!mounted) return;
                navigator.pop();
                final result = await navigator.push(
                  MaterialPageRoute(
                    builder: (context) => BatchAddScreen(eventBook: _book),
                  ),
                );
                if (result == true) _loadData();
              },
            ),
            Divider(
                height: 1,
                indent: 72,
                endIndent: 16,
                color: AppTheme.colors(context).border),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color:
                      AppTheme.colors(context).primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.content_paste,
                    color: AppTheme.colors(context).primary),
              ),
              title: const Text('粘贴名单'),
              subtitle: const Text('先核对姓名与金额，再一次性录入'),
              onTap: () async {
                final navigator = Navigator.of(context);
                if (!await _canEdit() || !mounted) return;
                navigator.pop();
                final decisions = <String, bool>{};
                final contactSelections = <int, (String, Guest)>{};
                await navigator.push(MaterialPageRoute(
                    builder: (pasteContext) => PasteImportScreen(
                        eventBook: _book,
                        onResetReview: () {
                          decisions.clear();
                          contactSelections.clear();
                        },
                        onSubmit: (records) async {
                          await submitPasteRecords(
                              service: _ledger,
                              book: _book,
                              records: records,
                              contactSelections: contactSelections,
                              reviewEntries: (review) => showEntryReview(
                                  pasteContext, review, decisions: decisions),
                              canSubmit: () =>
                                  mounted && _securityService.isUnlocked.value,
                              resolveContact: (row, candidates) =>
                                  pickPasteContact(
                                      pasteContext, row.name, candidates,
                                      lineNumber: row.lineNumber,
                                      amountCents: row.amountCents));
                        })));
                if (mounted) await _loadData();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('活动簿'),
        actions: [
          IconButton(
              onPressed: _openReview,
              tooltip: '活动核账',
              icon: const Icon(Icons.fact_check_outlined))
        ],
        centerTitle: true,
        backgroundColor: LedgerColors.of(context).paper,
        elevation: 0,
      ),
      backgroundColor: AppTheme.colors(context).background,
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : AppRefresh(
                onRefresh: () => _loadData(throwOnError: true),
                child: CustomScrollView(
                  physics: AppRefresh.physics,
                  slivers: [
                    SliverToBoxAdapter(
                        child: EventLedgerHeader(
                            book: _book,
                            count: _gifts.length,
                            received: _totalReceived,
                            sent: _totalSent,
                            onReview: _openReview)),
                    SliverToBoxAdapter(
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                            child: Text('礼金明细',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 18,
                                    color: LedgerColors.of(context).ink)))),
                    if (_gifts.isEmpty)
                      SliverToBoxAdapter(
                          child: EmptyStateWidget(
                              data: EmptyStateData(
                                  icon: Icons.receipt_long_outlined,
                                  title: '暂无礼金记录',
                                  subtitle: '从第一笔往来开始',
                                  actionText: _book.isClosed ? '查看核账' : '立即录入',
                                  onAction: _book.isClosed
                                      ? _openReview
                                      : _showAddMenu))),
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 100),
                        sliver: SliverList.builder(
                            itemCount: _gifts.length,
                            itemBuilder: (context, index) {
                              final gift = _gifts[index];
                              return GiftListItem(
                                  gift: gift,
                                  guest: _guestMap[gift.guestId],
                                  onTap: () async {
                                    if (!await _verifySecurityLock() ||
                                        !mounted) {
                                      return;
                                    }
                                    _showGiftDetail(
                                        gift, _guestMap[gift.guestId]);
                                  });
                            })),
                  ],
                ),
              ),
      )),
      floatingActionButton: _book.isClosed
          ? null
          : FloatingActionButton.extended(
              onPressed: _showAddMenu,
              elevation: 1,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              label: const Text('记一笔'),
              icon: const Icon(Icons.add),
            ),
    );
  }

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
          child: SingleChildScrollView(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              Divider(height: 1, color: AppTheme.colors(context).border),
              const SizedBox(height: 16),
              _buildDetailRow('类型', gift.isReceived ? '收礼' : '送礼'),
              _buildDetailRow('事由', gift.eventType),
              _buildDetailRow('金额', '¥${gift.amount.toStringAsFixed(2)}'),
              _buildDetailRow(
                  '渠道', PaymentMethods.labels[gift.paymentMethod] ?? '未分类'),
              _buildDetailRow(
                  '日期', DateFormat('yyyy年MM月dd日').format(gift.date)),
              _buildDetailRow('农历', LunarUtils.getFullLunarString(gift.date)),
              if (gift.note != null && gift.note!.isNotEmpty)
                _buildDetailRow('备注', gift.note!),
              const SizedBox(height: 12),
              RecordAttachmentEntry(gift: gift),
              const SizedBox(height: 12),
              if (!_book.isClosed)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          if (!await _canEdit()) return;
                          if (!mounted) return;

                          navigator.pop();
                          final result = await navigator.push(
                            MaterialPageRoute(
                              builder: (context) => AddRecordScreen(
                                  editingGift: gift, editingGuest: guest),
                            ),
                          );
                          if (result == true) _loadData();
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('编辑'),
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          if (!await _canEdit()) return;
                          if (!mounted) return;

                          navigator.pop();
                          _confirmDelete(gift, guestName);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('删除'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.colors(context).error,
                          foregroundColor:
                              Theme.of(context).colorScheme.onError,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          )),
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

  void _confirmDelete(Gift gift, String guestName) {
    showDialog(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('确认删除'),
        content: PrivacyAwareText(
          '确定要删除这条记录吗？\n\n$guestName · ${gift.eventType}\n¥${formatMoney(gift.amount)}',
          mask: '确定要删除这条记录吗？\n\n金额和姓名已隐藏',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final messenger = ScaffoldMessenger.of(context);

              if (!await _canEdit()) return;
              if (!mounted || !context.mounted) return;
              try {
                await _db.deleteGift(gift.id!);
              } catch (_) {
                messenger.showSnackBar(
                    const SnackBar(content: Text('删除未完成，请刷新后重试')));
                return;
              }
              if (!mounted || !context.mounted) return;

              navigator.pop();
              _loadData();
              messenger.showSnackBar(
                const SnackBar(content: Text('已删除')),
              );
            },
            style: FilledButton.styleFrom(
                backgroundColor: AppTheme.colors(context).error,
                foregroundColor: Theme.of(context).colorScheme.onError),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}
