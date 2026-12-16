import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:flutter/material.dart';

import '../widgets/app_refresh.dart';
import 'package:intl/intl.dart';
import '../models/event_book.dart';
import '../services/storage_service.dart';
import '../services/security_service.dart';
import '../services/event_book_list_computation_service.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import '../utils/security_unlock.dart';
import '../widgets/event_book_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/lunar_calendar_picker.dart';
import '../widgets/privacy_aware_text.dart';
import '../widgets/privacy/privacy_guard.dart';
import 'event_book_detail_screen.dart';

class EventBookListScreen extends StatefulWidget {
  const EventBookListScreen({super.key, this.storageService});

  final StorageService? storageService;

  @override
  State<EventBookListScreen> createState() => _EventBookListScreenState();
}

class _EventBookListScreenState extends State<EventBookListScreen> {
  late final StorageService _db = widget.storageService ?? StorageService();
  final EventBookListComputationService _computationService =
      const EventBookListComputationService();
  List<EventBook> _eventBooks = [];
  Map<int, int> _giftCounts = {};
  bool _isLoading = true;
  bool _hasLoadedOnce = false;
  int _loadVersion = 0;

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
      final books = await _db.getAllEventBooks();
      final bookIds = books
          .where((book) => book.id != null)
          .map((book) => book.id!)
          .toList(growable: false);
      final counts = await _db.getEventBookGiftCounts(bookIds);
      if (!mounted || version != _loadVersion) return;
      final snapshot = _computationService.buildSnapshot(
        eventBooks: books,
        giftCounts: counts,
      );

      if (mounted) {
        setState(() {
          _eventBooks = snapshot.eventBooks;
          _giftCounts = snapshot.giftCounts;
          _hasLoadedOnce = true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      setState(() => _isLoading = false);
      if (throwOnError) rethrow;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('活动簿暂时未能载入，请下拉重试')),
      );
    }
  }

  Future<void> _showCreateOrEditDialog([EventBook? eventBook]) async {
    if (eventBook != null && !await SecurityService().ensureUnlocked(context)) {
      return;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PrivacyGuard(
        child: _EventBookForm(
          eventBook: eventBook,
          onSubmit: (newBook) async {
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);

            if (eventBook != null &&
                !await SecurityService().ensureUnlocked(context)) {
              return;
            }
            if (!mounted || !context.mounted) return;
            try {
              if (eventBook == null) {
                await _db.insertEventBook(newBook);
              } else {
                await _db.updateEventBook(newBook);
              }
              if (!mounted || !context.mounted) return;

              navigator.pop();
              _loadData();
              messenger.showSnackBar(
                SnackBar(content: Text(eventBook == null ? '已创建' : '已更新')),
              );
            } catch (e) {
              if (!mounted || !context.mounted) return;
              messenger.showSnackBar(
                SnackBar(content: Text('保存失败: $e')),
              );
            }
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(EventBook eventBook) async {
    if (!await SecurityService().ensureUnlocked(context)) return;
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('确认删除'),
        content: PrivacyAwareText(
          '确定要删除活动簿 "${eventBook.name}" 吗？\n删除后，该活动簿下的所有礼金记录也将一并删除，且不可恢复。',
          mask: '确定要删除这个活动簿吗？\n删除后，该活动簿下的所有礼金记录也将一并删除，且不可恢复。',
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

              if (!await SecurityService().ensureUnlocked(context)) return;
              if (!mounted || !context.mounted) return;
              try {
                await _db.deleteEventBook(eventBook.id!);
                if (!mounted || !context.mounted) return;

                navigator.pop(); // Close dialog
                _loadData();
                messenger.showSnackBar(
                  const SnackBar(content: Text('已删除')),
                );
              } catch (e) {
                if (!mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text('删除失败: $e')),
                );
              }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('活动簿',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
        centerTitle: true,
        backgroundColor: AppTheme.colors(context).surface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : AppRefresh(
              onRefresh: () => _loadData(throwOnError: true),
              child: CustomScrollView(
                physics: AppRefresh.physics,
                slivers: [
                  if (_eventBooks.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateWidget(
                        data: EmptyStateData(
                          icon: Icons.book_outlined,
                          title: '暂无活动簿',
                          subtitle: '点击下方按钮新建活动簿',
                          actionText: '新建活动簿',
                          onAction: () => _showCreateOrEditDialog(),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.all(16),
                      sliver: SliverList.builder(
                        itemCount: _eventBooks.length,
                        itemBuilder: (context, index) {
                          final book = _eventBooks[index];
                          return EventBookCard(
                            eventBook: book,
                            giftCount: _giftCounts[book.id] ?? 0,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      EventBookDetailScreen(eventBook: book),
                                ),
                              ).then((_) => _loadData());
                            },
                            onEdit: () => _showCreateOrEditDialog(book),
                            onDelete: () => _confirmDelete(book),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateOrEditDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _EventBookForm extends StatefulWidget {
  final EventBook? eventBook;
  final Function(EventBook) onSubmit;

  const _EventBookForm({this.eventBook, required this.onSubmit});

  @override
  State<_EventBookForm> createState() => _EventBookFormState();
}

class _EventBookFormState extends State<_EventBookForm> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _typeController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.eventBook != null) {
      _nameController.text = widget.eventBook!.name;
      _typeController.text = widget.eventBook!.type;
      _noteController.text = widget.eventBook!.note ?? '';
      _selectedDate = widget.eventBook!.date;
    } else {
      // Default values for new book
      _typeController.text = '酒席'; // Common default
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _typeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => LunarCalendarPicker(
        initialDate: _selectedDate,
        firstDate: DateTime(2000),
        lastDate: DateTime(2101),
      ),
    );
    if (picked != null && mounted && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  InputDecoration _buildInputDecoration(String label,
      {String? hint, IconData? icon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon != null
          ? Icon(icon, color: AppTheme.colors(context).primary)
          : null,
      labelStyle: TextStyle(
        color: AppTheme.colors(context).textPrimary,
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: TextStyle(
        color: AppTheme.colors(context).primary,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(color: AppTheme.colors(context).textSecondary),
      filled: true,
      fillColor: AppTheme.colors(context).surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
            color:
                AppTheme.colors(context).textSecondary.withValues(alpha: 0.35)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
            color:
                AppTheme.colors(context).textSecondary.withValues(alpha: 0.35)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            BorderSide(color: AppTheme.colors(context).primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lunarStr = LunarUtils.getLunarDateString(_selectedDate);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context).border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  widget.eventBook == null ? '新建活动簿' : '编辑活动簿',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.colors(context).textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                // Name field
                TextFormField(
                  controller: _nameController,
                  style: TextStyle(color: AppTheme.colors(context).textPrimary),
                  decoration: _buildInputDecoration(
                    '活动名称',
                    hint: '例如：我的婚礼、孩子满月',
                    icon: Icons.celebration,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return '请输入活动名称';
                    }
                    if (value.length > 30) return '名称不能超过30个字';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Type field
                TextFormField(
                  controller: _typeController,
                  style: TextStyle(color: AppTheme.colors(context).textPrimary),
                  decoration: _buildInputDecoration(
                    '类型',
                    hint: '酒席、宴会...',
                    icon: Icons.local_activity,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return '请输入类型';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Date picker
                InkWell(
                  onTap: _selectDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context).surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppTheme.colors(context)
                              .textSecondary
                              .withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today,
                            color: AppTheme.colors(context).primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '活动日期',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.colors(context).textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${DateFormat('yyyy年MM月dd日').format(_selectedDate)} ($lunarStr)',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.colors(context).textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right,
                            color: AppTheme.colors(context).textSecondary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Note field
                TextFormField(
                  controller: _noteController,
                  style: TextStyle(color: AppTheme.colors(context).textPrimary),
                  decoration: _buildInputDecoration(
                    '备注 (可选)',
                    icon: Icons.notes,
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      final lunar =
                          LunarUtils.getLunarDateString(_selectedDate);
                      final book = widget.eventBook?.copyWith(
                            name: _nameController.text.trim(),
                            type: _typeController.text.trim(),
                            date: _selectedDate,
                            lunarDate: lunar,
                            note: _noteController.text.trim(),
                          ) ??
                          EventBook(
                            name: _nameController.text.trim(),
                            type: _typeController.text.trim(),
                            date: _selectedDate,
                            lunarDate: lunar,
                            note: _noteController.text.trim(),
                          );
                      widget.onSubmit(book);
                    }
                  },
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('保存',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
