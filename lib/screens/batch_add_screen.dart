import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/event_book.dart';
import '../models/gift.dart';
import '../models/guest.dart';
import '../models/ledger/model_values.dart';
import '../services/ledger/ledger_service.dart';
import '../services/ledger/entry_review.dart';
import '../widgets/ledger/entry_review_sheet.dart';
import '../widgets/add_record/contact_identity_picker.dart';
import '../widgets/add_record/payment_method_field.dart';
import '../services/app_settings_service.dart';
import '../services/security_service.dart';
import '../widgets/privacy/privacy_guard.dart';
import '../theme/app_theme.dart';
import '../utils/lunar_utils.dart';
import '../widgets/custom_toast.dart';
import '../widgets/lunar_calendar_picker.dart';

class BatchAddScreen extends StatefulWidget {
  final EventBook eventBook;
  final LedgerService? ledgerService;

  const BatchAddScreen(
      {super.key, required this.eventBook, this.ledgerService});

  @override
  State<BatchAddScreen> createState() => _BatchAddScreenState();
}

class _BatchRow {
  _BatchRow({required this.isReceived});

  final TextEditingController nameController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  bool isReceived;
  String? paymentMethod;
  Guest? selectedGuest;
  String relationship = RelationshipTypes.friend;
  DateTime? customDate; // If null, use event book date
  String key = UniqueKey().toString();

  void dispose() {
    nameController.dispose();
    amountController.dispose();
  }
}

class _BatchAddScreenState extends State<BatchAddScreen> {
  LedgerService get _ledger => widget.ledgerService ?? const LedgerService();
  final List<_BatchRow> _rows = [];
  bool _isSaving = false;
  bool _isWriting = false;
  bool _defaultIsReceived = true;
  String _paymentMethod = 'unknown';
  final _duplicateDecisions = <String, bool>{};

  // Header display only
  late DateTime _defaultDate;
  late String _defaultEventType;

  @override
  void initState() {
    super.initState();
    _defaultDate = widget.eventBook.date;
    _defaultEventType = widget.eventBook.type;
    for (int i = 0; i < 3; i++) {
      _rows.add(_BatchRow(isReceived: _defaultIsReceived));
    }
    _loadDefaultIsReceived();
  }

  Future<void> _loadDefaultIsReceived() async {
    final value = await AppSettingsService().getDefaultIsReceived();
    if (!mounted) return;
    setState(() {
      _defaultIsReceived = value;
      for (final row in _rows) {
        row.isReceived = value;
      }
    });
  }

  @override
  void dispose() {
    for (var row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addNewRow() {
    setState(() {
      _rows.add(_BatchRow(isReceived: _defaultIsReceived));
    });
  }

  void _removeRow(int index) {
    if (_rows.length <= 1) return;
    setState(() {
      final row = _rows.removeAt(index);
      row.dispose();
    });
  }

  Future<void> _selectRowDate(_BatchRow row) async {
    final DateTime initial = row.customDate ?? _defaultDate;
    final DateTime? picked = await showDialog<DateTime>(
      context: context,
      builder: (context) => LunarCalendarPicker(
        initialDate: initial,
        firstDate: DateTime(2000),
        lastDate: DateTime(2101),
      ),
    );
    if (picked != null && mounted && _rows.contains(row)) {
      setState(() => row.customDate = picked);
    }
  }

  void _selectRowRelationship(_BatchRow row) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppTheme.colors(context).surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('选择关系',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: RelationshipTypes.all.map((t) {
                final isSelected = t == row.relationship;
                return ChoiceChip(
                  label: Text(t),
                  selected: isSelected,
                  onSelected: (val) {
                    if (val) {
                      setState(() => row.relationship = t);
                      Navigator.pop(context);
                    }
                  },
                  selectedColor:
                      AppTheme.colors(context).primary.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? AppTheme.colors(context).primary
                        : AppTheme.colors(context).textPrimary,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  backgroundColor: AppTheme.colors(context).surfaceVariant,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAll() async {
    if (!SecurityService().isUnlocked.value || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final activeRows = _rows
          .where((row) =>
              row.nameController.text.trim().isNotEmpty ||
              row.amountController.text.trim().isNotEmpty)
          .toList();
      if (activeRows.isEmpty) throw StateError('请至少填写一条记录');
      for (final row in activeRows) {
        final name = row.nameController.text.trim();
        final rawAmount = row.amountController.text.trim();
        final amount = double.tryParse(rawAmount);
        if (name.isEmpty) throw StateError('每条记录都需要姓名');
        if (amount == null ||
            !amount.isFinite ||
            amount <= 0 ||
            !RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(rawAmount)) {
          throw StateError('金额须为大于零、最多两位小数的数字');
        }
      }

      final existingGuests = await _ledger.loadContacts();
      if (!mounted) return;
      final newContacts = <Guest>[];
      for (final row in activeRows) {
        final name = row.nameController.text.trim();
        if (row.selectedGuest?.name == name) {
          if (row.selectedGuest!.id == null) {
            newContacts.add(row.selectedGuest!);
          }
          continue;
        }
        final matches = [...existingGuests, ...newContacts]
            .where((guest) => guest.name == name)
            .toList();
        final Guest? guest;
        if (matches.isEmpty) {
          guest = Guest(
              name: name,
              relationship: row.relationship,
              stableId: newStableId());
        } else {
          guest = await chooseContactIdentity(context,
              name: name,
              candidates: matches,
              relationship: row.relationship,
              title: '第 ${_rows.indexOf(row) + 1} 行记给谁？');
        }
        if (guest == null || !mounted || !SecurityService().isUnlocked.value) {
          return;
        }
        row.selectedGuest = guest;
        if (guest.id == null &&
            !newContacts.any((item) => item.stableId == guest!.stableId)) {
          newContacts.add(guest);
        }
      }

      final gifts = <Gift>[];
      final guests = <Guest>[];
      for (final row in activeRows) {
        final guest = row.selectedGuest!;
        guests.add(guest);
        gifts.add(Gift(
          guestId: guest.id ?? 0,
          amount: double.parse(row.amountController.text.trim()),
          isReceived: row.isReceived,
          eventType: _defaultEventType,
          eventBookId: widget.eventBook.id,
          date: row.customDate ?? _defaultDate,
          paymentMethod: row.paymentMethod ?? _paymentMethod,
        ));
      }
      final review = await _ledger.reviewEntries([
        for (var i = 0; i < gifts.length; i++)
          GiftEntry(
              gift: gifts[i],
              guest: guests[i],
              lineNumber: _rows.indexOf(activeRows[i]) + 1),
      ]);
      if (!mounted || !SecurityService().isUnlocked.value) return;
      final accepted = await showEntryReview(context, review,
          decisions: _duplicateDecisions);
      if (accepted == null || !mounted || !SecurityService().isUnlocked.value) {
        return;
      }
      setState(() => _isWriting = true);
      final count = accepted.isEmpty
          ? 0
          : await _ledger.insertGiftEntries(
              accepted.map((entry) => entry.gift).toList(),
              accepted.map((entry) => entry.guest).toList(),
              guard: review.guard);
      if (mounted) {
        CustomToast.show(context, '成功录入 $count 条记录');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) CustomToast.show(context, '保存失败: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isWriting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PrivacyGuard(
        child: Scaffold(
      backgroundColor: AppTheme.colors(context).background,
      appBar: AppBar(
        title:
            const Text('批量录入', style: TextStyle(fontWeight: FontWeight.w600)),
        centerTitle: true,
        backgroundColor: AppTheme.colors(context).background,
        elevation: 0,
        leading: BackButton(color: AppTheme.colors(context).textPrimary),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: TextButton(
              onPressed: _isSaving ? null : _saveAll,
              style: TextButton.styleFrom(
                backgroundColor:
                    AppTheme.colors(context).primary.withValues(alpha: 0.1),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: _isWriting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('保存',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.colors(context).primary)),
            ),
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _isSaving,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: PaymentMethodField(
                  key: const ValueKey('batch-default-payment'),
                  value: _paymentMethod,
                  label: '默认收付款渠道',
                  cardSurface: true,
                  onChanged: (value) => setState(() => _paymentMethod = value)),
            ),
            // Header Card (Read Only)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: AppTheme.colors(context).surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    offset: const Offset(0, 4),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Icon
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context)
                          .primary
                          .withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.book_rounded,
                        color: AppTheme.colors(context).primary, size: 20),
                  ),
                  const SizedBox(width: 16),
                  // Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _defaultEventType,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.colors(context).textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Text(
                              DateFormat('yyyy.MM.dd').format(_defaultDate),
                              style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.colors(context).textSecondary,
                                  fontWeight: FontWeight.bold),
                            ),
                            Text(
                              LunarUtils.getLunarDateString(_defaultDate),
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.colors(context)
                                      .textSecondary
                                      .withValues(alpha: 0.7)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.colors(context).surfaceVariant,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text('默认',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: AppTheme.colors(context)
                                          .textSecondary)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Rows List
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                itemCount: _rows.length,
                separatorBuilder: (ctx, i) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _buildCompactRow(index);
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _isSaving ? null : _addNewRow,
        backgroundColor: AppTheme.colors(context).primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        child: const Icon(Icons.add),
      ),
    ));
  }

  Widget _buildCompactRow(int index) {
    final row = _rows[index];
    final dateStr = row.customDate == null
        ? '默认日期'
        : DateFormat('MM.dd').format(row.customDate!);
    final isCustomDate = row.customDate != null;

    return Container(
      key: ValueKey(row.key),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              offset: const Offset(0, 2),
              blurRadius: 4),
        ],
      ),
      child: Column(
        children: [
          // Row 1: Index | Name | Amount
          Row(
            children: [
              // Index
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: AppTheme.colors(context).surfaceVariant,
                  shape: BoxShape.circle,
                ),
                child: Center(
                    child: Text('${index + 1}',
                        style: TextStyle(
                            color: AppTheme.colors(context).textSecondary,
                            fontSize: 10,
                            fontWeight: FontWeight.bold))),
              ),
              const SizedBox(width: 12),

              // Name
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.colors(context).surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    controller: row.nameController,
                    enabled: !_isSaving,
                    onChanged: (_) => row.selectedGuest = null,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600),
                    maxLength: 20,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(
                          RegExp(r'[\d\s]')), // No digits or spaces
                    ],
                    decoration: InputDecoration(
                      hintText: '姓名',
                      hintStyle: TextStyle(
                          color: AppTheme.colors(context).textSecondary,
                          fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                      counterText: '', // Hide character counter
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Amount
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.colors(context).surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    controller: row.amountController,
                    enabled: !_isSaving,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    maxLength: 10,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(
                          r'^\d*\.?\d{0,2}')), // Digits only, max 2 decimals
                    ],
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.colors(context).primary),
                    decoration: InputDecoration(
                      hintText: '金额',
                      hintStyle: TextStyle(
                          color: AppTheme.colors(context).textSecondary,
                          fontSize: 13),
                      border: InputBorder.none,
                      isDense: true,
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      prefixText: '¥',
                      prefixStyle: TextStyle(
                          color: AppTheme.colors(context).primary,
                          fontSize: 12),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          PaymentMethodField(
            key: ValueKey('batch-payment-$index'),
            value: row.paymentMethod ?? 'default',
            defaultValue: _paymentMethod,
            onChanged: (value) => setState(
                () => row.paymentMethod = value == 'default' ? null : value),
          ),
          const SizedBox(height: 12),
          // Row 2: Relationship | Date | Type | Delete
          Row(
            children: [
              // Relationship
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () => _selectRowRelationship(row),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.colors(context)
                          .warning
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.people_outline_rounded,
                            size: 14, color: AppTheme.colors(context).warning),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            row.relationship,
                            style: TextStyle(
                                color: AppTheme.colors(context).warning,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Date
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () => _selectRowDate(row),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    decoration: BoxDecoration(
                      color: isCustomDate
                          ? AppTheme.colors(context)
                              .primary
                              .withValues(alpha: 0.08)
                          : AppTheme.colors(context).surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.calendar_today_rounded,
                            size: 12,
                            color: isCustomDate
                                ? AppTheme.colors(context).primary
                                : AppTheme.colors(context).textSecondary),
                        const SizedBox(width: 4),
                        Flexible(
                            child: Text(
                          dateStr,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: isCustomDate
                                  ? AppTheme.colors(context).primary
                                  : AppTheme.colors(context).textSecondary,
                              fontSize: 12,
                              fontWeight: isCustomDate
                                  ? FontWeight.bold
                                  : FontWeight.normal),
                        )),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Type (Receive/Send)
              GestureDetector(
                onTap: () => setState(() => row.isReceived = !row.isReceived),
                child: Container(
                  width: 50,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: row.isReceived
                        ? AppTheme.colors(context)
                            .primary
                            .withValues(alpha: 0.12)
                        : AppTheme.colors(context)
                            .accent
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: row.isReceived
                          ? AppTheme.colors(context)
                              .primary
                              .withValues(alpha: 0.3)
                          : AppTheme.colors(context)
                              .accent
                              .withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      row.isReceived ? '收礼' : '送礼',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: row.isReceived
                            ? AppTheme.colors(context).primary
                            : AppTheme.colors(context).accent,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Delete
              GestureDetector(
                onTap: () => _removeRow(index),
                child: Icon(Icons.remove_circle_outline,
                    size: 20, color: AppTheme.colors(context).textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
