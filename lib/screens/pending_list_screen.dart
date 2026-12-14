import 'package:flutter/services.dart';
import '../utils/share_origin.dart';
import '../widgets/app_selection.dart';
import '../widgets/app_refresh.dart';
import '../widgets/reminder_composer.dart';
import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../services/storage_service.dart';
import '../services/pending_list_computation_service.dart';
import '../services/reminder_service.dart';
import '../services/template_service.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import '../widgets/custom_toast.dart';
import '../services/export_service.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import '../widgets/records/pending_gift_card.dart';
import '../widgets/slidable/unified_slidable_pane.dart';
import 'add_record_screen.dart';

abstract class PendingListStorage {
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
  Future<List<Gift>> getUnreturnedGifts();
  Future<List<Gift>> getPendingReceipts();
  Future<List<Guest>> getAllGuests();
  Future<int> updateReturnStatus(
    int giftId, {
    required bool isReturned,
    int? relatedRecordId,
  });
  Future<int> incrementRemindedCount(int giftId);
}

class _PendingListStorageAdapter implements PendingListStorage {
  _PendingListStorageAdapter(this._storageService);

  final StorageService _storageService;

  @override
  void addListener(VoidCallback listener) =>
      _storageService.addListener(listener);

  @override
  Future<List<Guest>> getAllGuests() => _storageService.getAllGuests();

  @override
  Future<int> incrementRemindedCount(int giftId) =>
      _storageService.incrementRemindedCount(giftId);

  @override
  Future<List<Gift>> getPendingReceipts() =>
      _storageService.getPendingReceipts();

  @override
  Future<List<Gift>> getUnreturnedGifts() =>
      _storageService.getUnreturnedGifts();

  @override
  void removeListener(VoidCallback listener) =>
      _storageService.removeListener(listener);

  @override
  Future<int> updateReturnStatus(
    int giftId, {
    required bool isReturned,
    int? relatedRecordId,
  }) {
    return _storageService.updateReturnStatus(
      giftId,
      isReturned: isReturned,
      relatedRecordId: relatedRecordId,
    );
  }
}

class PendingListScreen extends StatefulWidget {
  final PendingListStorage? storageService;

  const PendingListScreen({super.key, this.storageService});

  @override
  State<PendingListScreen> createState() => _PendingListScreenState();
}

class _PendingListScreenState extends State<PendingListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final PendingListStorage _storageService;
  final PendingListComputationService _pendingListComputationService =
      const PendingListComputationService();
  final _reminderService = ReminderService();
  final _templateService = TemplateService();
  final _exportService = ExportService();
  final _securityService = SecurityService();

  /// 验证安全锁，返回是否通过验证（统一入口）
  Future<bool> _verifySecurityLock() =>
      _securityService.ensureUnlocked(context);

  List<Gift> _unreturnedGifts = [];
  List<Gift> _pendingReceipts = [];
  Map<int, Guest> _guestMap = {};
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  Future<void>? _loadOperation;
  bool _reloadQueued = false;
  String? _loadError;
  bool _isExporting = false;
  final _exportButtonKey = GlobalKey();

  // 排序选项
  String _sortBy = 'days'; // days, amount, relationship
  bool _sortAscending = false; // false=降序（天数多/金额大优先）

  @override
  void initState() {
    super.initState();
    _storageService =
        widget.storageService ?? _PendingListStorageAdapter(StorageService());
    _tabController = TabController(length: 2, vsync: this);
    // 监听 StorageService 变化，自动刷新数据
    _storageService.addListener(_onDataChanged);
    _loadData();
  }

  /// StorageService 数据变化时的回调
  void _onDataChanged() {
    if (!mounted) return;
    if (_loadOperation != null) {
      _reloadQueued = true;
    } else {
      _loadData();
    }
  }

  @override
  void dispose() {
    _storageService.removeListener(_onDataChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool throwOnError = false}) async {
    if (!mounted) return;
    // 两个标签和后台通知共用一次读取；每个调用方仍可决定是否接收失败。
    final operation = _loadOperation ??= _readSnapshot();
    try {
      await operation;
    } catch (_) {
      if (throwOnError) rethrow;
    } finally {
      if (identical(_loadOperation, operation)) _loadOperation = null;
    }
  }

  Future<void> _readSnapshot() async {
    if (!_hasLoadedOnce && !_isLoading) {
      setState(() => _isLoading = true);
    }
    try {
      do {
        _reloadQueued = false;
        final results = await Future.wait<Object?>([
          _storageService.getUnreturnedGifts(),
          _storageService.getPendingReceipts(),
          _storageService.getAllGuests(),
        ]);
        if (!mounted) return;
        // 读取期间发生写入时重新取快照，不将过期结果短暂显示出来。
        if (_reloadQueued) continue;
        final snapshot = _pendingListComputationService.buildSnapshot(
          unreturnedGifts: results[0] as List<Gift>,
          pendingReceipts: results[1] as List<Gift>,
          guests: results[2] as List<Guest>,
          sortBy: _sortBy,
          sortAscending: _sortAscending,
        );
        setState(() {
          _guestMap = snapshot.guestMap;
          _unreturnedGifts = snapshot.unreturnedGifts;
          _pendingReceipts = snapshot.pendingReceipts;
          _hasLoadedOnce = true;
          _isLoading = false;
          _loadError = null;
        });
      } while (_reloadQueued);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (!_hasLoadedOnce) _loadError = '暂时无法载入清单，请重试。';
        });
      }
      rethrow;
    }
  }

  Color _getStatusColor(DateTime date) {
    final days = _reminderService.getDaysPassed(date);
    if (days < 90) return AppTheme.colors(context).success;
    if (days < 180) return AppTheme.colors(context).warning;
    return AppTheme.colors(context).error;
  }

  void _sortLists() {
    final snapshot = _pendingListComputationService.buildSnapshot(
      unreturnedGifts: _unreturnedGifts,
      pendingReceipts: _pendingReceipts,
      guests: _guestMap.values.toList(growable: false),
      sortBy: _sortBy,
      sortAscending: _sortAscending,
    );
    setState(() {
      _unreturnedGifts = snapshot.unreturnedGifts;
      _pendingReceipts = snapshot.pendingReceipts;
    });
  }

  void _showSortMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppTheme.colors(context).surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.colors(context).border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text('排序方式',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            _buildSortOption('days', '按天数', Icons.schedule),
            _buildSortOption('amount', '按金额', Icons.attach_money),
            _buildSortOption('relationship', '按关系', Icons.people_outline),
            const Divider(),
            ListTile(
              leading: Icon(
                  _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                  color: AppTheme.colors(context).primary),
              title: Text(_sortAscending ? '升序（小→大）' : '降序（大→小）'),
              onTap: () {
                Navigator.pop(context);
                setState(() => _sortAscending = !_sortAscending);
                _sortLists();
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSortOption(String value, String label, IconData icon) {
    final isSelected = _sortBy == value;
    return ListTile(
      leading: Icon(icon,
          color: isSelected
              ? AppTheme.colors(context).primary
              : AppTheme.colors(context).textSecondary),
      title: Text(label,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? AppTheme.colors(context).primary
                : AppTheme.colors(context).textPrimary,
          )),
      trailing: isSelected
          ? Icon(Icons.check, color: AppTheme.colors(context).primary)
          : null,
      onTap: () {
        Navigator.pop(context);
        setState(() => _sortBy = value);
        _sortLists();
      },
    );
  }

  Future<void> _exportCurrentList() async {
    if (_isExporting) return;
    final isUnreturned = _tabController.index == 0;
    final gifts =
        List<Gift>.of(isUnreturned ? _unreturnedGifts : _pendingReceipts);
    final listType = isUnreturned ? '未还' : '待收';
    if (gifts.isEmpty) {
      CustomToast.show(context, '当前清单为空，无需导出');
      return;
    }
    setState(() => _isExporting = true);
    try {
      if (!await _verifySecurityLock() || !mounted) return;
      final path = await _exportService.exportPendingListToExcel(
          gifts: gifts, guestMap: Map.of(_guestMap), listType: listType);
      if (path == null || !mounted) return;
      if (!_exportService.pendingListUsesShareSheet) {
        CustomToast.show(
            context, path.startsWith('已开始下载') ? path : '已保存：$listType清单');
        return;
      }
      final result = await _exportService.shareFile(path,
          sharePositionOrigin:
              shareOriginFor(_exportButtonKey.currentContext ?? context));
      if (mounted && result.status != ShareResultStatus.dismissed) {
        CustomToast.show(
            context,
            result.status == ShareResultStatus.success
                ? '已导出：$listType清单'
                : '清单已生成，请在分享面板选择保存到文件');
      }
    } catch (_) {
      if (mounted) CustomToast.show(context, '导出未完成，请重试或检查保存位置', isError: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _getDaysText(DateTime date) {
    final days = _reminderService.getDaysPassed(date);
    return '已过$days天';
  }

  Future<void> _markAsReturned(Gift gift) async {
    final guest = _guestMap[gift.guestId];

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddRecordScreen(
          prefillGuestId: gift.guestId,
          prefillGuestName: guest?.name,
          prefillEventType: gift.eventType,
          prefillAmount: gift.amount,
          prefillIsReceived: !gift.isReceived,
          relatedGiftId: gift.id,
        ),
      ),
    );

    if (result == true) {
      await _loadData();
    }
  }

  Future<void> _showReminderDialog(Gift gift) async {
    // “提醒话术”仅适用于“待收”（我送礼后希望对方后续回礼）的场景
    if (gift.isReceived) return;

    final guest = _guestMap[gift.guestId];
    if (guest == null) return;

    // 检查提醒次数
    if (gift.remindedCount >= 3) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AppDialog(
          title: const Text('确认提醒'),
          content: const Text('已提醒多次，确认再发？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    final templates = await _templateService.getTemplates();
    final useFuzzy = await _templateService.getUseFuzzyAmount();
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => ReminderComposer(
        templates: templates,
        recipient: guest.name,
        eventType: gift.eventType,
        amount: gift.amount,
        initialFuzzyAmount: useFuzzy,
        onCopy: (text) async {
          if (!await _verifySecurityLock() || !mounted) return false;
          await Clipboard.setData(ClipboardData(text: text));
          if (mounted) CustomToast.show(context, '话术已复制');
          return true;
        },
        onShare: (text, origin) async {
          if (!await _verifySecurityLock() || !mounted) return false;
          final result =
              await Share.shareWithResult(text, sharePositionOrigin: origin);
          if (result.status != ShareResultStatus.success) {
            if (mounted && result.status == ShareResultStatus.unavailable) {
              CustomToast.show(context, '无法确认分享结果，未增加提醒次数；也可复制话术发送');
            }
            return false;
          }
          await _storageService.incrementRemindedCount(gift.id!);
          if (mounted) {
            CustomToast.show(context, '已分享话术');
            await _loadData();
          }
          return true;
        },
      ),
    );
  }

  Future<void> _openEditRecord(Gift gift) async {
    final guest = _guestMap[gift.guestId];
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddRecordScreen(
          editingGift: gift,
          editingGuest: guest,
        ),
      ),
    );
    if (result == true) _loadData();
  }

  Future<void> _showContextMenu(Gift gift, Offset position) async {
    final action = await showAppChoiceSheet<String>(
        context: context,
        title: '人情记录操作',
        choices: [
          AppChoice(
              value: 'return',
              label: Text(gift.isReceived ? '还账' : '收账'),
              icon: Icons.check_circle_outline_rounded),
          if (!gift.isReceived)
            const AppChoice(
                value: 'remind',
                label: Text('提醒一下'),
                icon: Icons.chat_bubble_outline_rounded),
          const AppChoice(
              value: 'edit', label: Text('编辑记录'), icon: Icons.edit_outlined),
        ]);
    if (!mounted) return;
    switch (action) {
      case 'return':
        await _markAsReturned(gift);
      case 'remind':
        await _showReminderDialog(gift);
      case 'edit':
        await _openEditRecord(gift);
    }
  }

  Widget _buildListItem(Gift gift) {
    final guest = _guestMap[gift.guestId];
    final statusColor = _getStatusColor(gift.date);
    final isReceived = gift.isReceived;
    final lunarDate = LunarUtils.getLunarDateString(gift.date);

    final content = PendingGiftCard(
      gift: gift,
      guest: guest,
      lunarDate: lunarDate,
      daysText: _getDaysText(gift.date),
      statusColor: statusColor,
    );

    // 桌面端使用右键菜单和长按菜单
    return GestureDetector(
      onSecondaryTapUp: (details) async {
        if (!await _verifySecurityLock()) return;
        _showContextMenu(gift, details.globalPosition);
      },
      onLongPressStart: (details) async {
        if (!await _verifySecurityLock()) return;
        _showContextMenu(gift, details.globalPosition);
      },
      onTap: () async {
        if (!await _verifySecurityLock()) return;
        // 如果需要点击查看详情，可以在这里添加逻辑
        // 目前暂时只做点击拦截
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ValueListenableBuilder<bool>(
          valueListenable: _securityService.isUnlocked,
          builder: (context, isUnlocked, _) {
            return UnifiedSlidablePane(
              enabled: isUnlocked,
              childEndPadding: 8,
              extentRatio: 0.52,
              actions: [
                UnifiedSlidableAction(
                  label: isReceived ? '还账' : '收账',
                  color: Colors.green,
                  onTap: () => _markAsReturned(gift),
                  icon: Icons.check_circle_outline,
                  showIcon: false,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                ),
                UnifiedSlidableAction(
                  label: isReceived
                      ? '编辑'
                      : (gift.remindedCount > 2 ? '已提醒' : '提醒'),
                  color: isReceived
                      ? const Color(0xFF2C2C2E)
                      : (gift.remindedCount > 2 ? Colors.grey : Colors.blue),
                  onTap: () => isReceived
                      ? _openEditRecord(gift)
                      : _showReminderDialog(gift),
                  icon: isReceived
                      ? Icons.edit_outlined
                      : (gift.remindedCount > 2
                          ? Icons.warning_amber_outlined
                          : Icons.message_outlined),
                  showIcon: false,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                ),
              ],
              child: content,
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isUnreturned) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isUnreturned ? Icons.inbox_outlined : Icons.outbox_outlined,
            size: 64,
            color:
                AppTheme.colors(context).textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            isUnreturned ? '暂无待还人情' : '暂无待收人情',
            style: TextStyle(
              fontSize: 16,
              color: AppTheme.colors(context).textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTab(bool isUnreturned) {
    final gifts = isUnreturned ? _unreturnedGifts : _pendingReceipts;
    return AppRefresh(
      isActive: () => _tabController.index == (isUnreturned ? 0 : 1),
      onRefresh: () => _loadData(throwOnError: true),
      child: ValueListenableBuilder<bool>(
        valueListenable: _securityService.isUnlocked,
        builder: (context, isUnlocked, child) => CustomScrollView(
          key: PageStorageKey(isUnreturned ? 'unreturned' : 'pending-receipts'),
          physics: AppRefresh.physics,
          slivers: [
            if (_loadError != null && !_hasLoadedOnce)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      OutlinedButton(
                          onPressed: _loadData, child: const Text('重试')),
                    ]),
                  ),
                ),
              )
            else if (gifts.isEmpty)
              SliverFillRemaining(
                  hasScrollBody: false, child: _buildEmptyState(isUnreturned))
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                sliver: SliverList.builder(
                  itemCount: gifts.length,
                  itemBuilder: (context, index) => _buildListItem(gifts[index]),
                ),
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
        title:
            const Text('待处理人情', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: _showSortMenu,
            tooltip: '排序',
          ),
          IconButton(
            key: _exportButtonKey,
            icon: _isExporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.file_download_outlined),
            onPressed: _isExporting ? null : _exportCurrentList,
            tooltip: '导出当前清单',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: '未还 (${_unreturnedGifts.length})'),
            Tab(text: '待收 (${_pendingReceipts.length})'),
          ],
          labelStyle: const TextStyle(fontWeight: FontWeight.w700),
          indicatorColor: AppTheme.colors(context).primary,
          labelColor: AppTheme.colors(context).primary,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [_buildListTab(true), _buildListTab(false)],
            ),
    );
  }
}
