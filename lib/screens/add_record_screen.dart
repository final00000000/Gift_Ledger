import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/gift.dart';
import '../models/event_book.dart';
import '../models/guest.dart';
import '../services/storage_service.dart';
import '../services/add_record_assist_service.dart';
import '../services/app_settings_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_toast.dart';
import '../widgets/lunar_calendar_picker.dart';
import '../widgets/add_record/add_record_form.dart';
import '../widgets/add_record/record_save_confirmation.dart';
import '../widgets/add_record/contact_identity_picker.dart';
import '../models/ledger/model_values.dart';
import '../services/ledger/ledger_service.dart';
import '../services/ledger/entry_review.dart';
import '../widgets/ledger/entry_review_sheet.dart';
import '../widgets/add_record/gift_link_picker.dart';
import '../widgets/privacy/privacy_guard.dart';
import '../widgets/privacy_aware_text.dart';
import '../services/security_service.dart';
import '../utils/record_note_policy.dart';
import '../utils/money_format.dart';

abstract class AddRecordStorage {
  Future<List<Guest>> getAllGuests();
  Future<int> updateGift(Gift gift);
  Future<int> updateGuest(Guest guest);
  Future<void> saveGiftWithGuest(Gift gift, Guest guest);
  Future<int> updateReturnStatus(
    int giftId, {
    required bool isReturned,
    int? relatedRecordId,
  });
  Future<List<Gift>> getUnreturnedGifts();
  Future<List<Gift>> getPendingReceipts();
}

class _AddRecordStorageAdapter implements AddRecordStorage {
  _AddRecordStorageAdapter(this._storageService);

  final StorageService _storageService;

  @override
  Future<List<Guest>> getAllGuests() => _storageService.getAllGuests();

  @override
  Future<List<Gift>> getPendingReceipts() =>
      _storageService.getPendingReceipts();

  @override
  Future<List<Gift>> getUnreturnedGifts() =>
      _storageService.getUnreturnedGifts();

  @override
  Future<void> saveGiftWithGuest(Gift gift, Guest guest) =>
      _storageService.saveGiftWithGuest(gift, guest);

  @override
  Future<int> updateGift(Gift gift) => _storageService.updateGift(gift);

  @override
  Future<int> updateGuest(Guest guest) => _storageService.updateGuest(guest);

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

class AddRecordScreen extends StatefulWidget {
  final Gift? editingGift;
  final Guest? editingGuest;
  // 预填参数（从清单页跳转时用）
  final int? prefillGuestId;
  final String? prefillGuestName;
  final String? prefillEventType;
  final double? prefillAmount;
  final bool? prefillIsReceived;
  final int? relatedGiftId; // 关联的原记录ID
  final int? initialEventBookId; // 初始活动簿ID
  final AddRecordStorage? storageService;
  final LedgerService? ledgerService;

  const AddRecordScreen({
    super.key,
    this.editingGift,
    this.editingGuest,
    this.prefillGuestId,
    this.prefillGuestName,
    this.prefillEventType,
    this.prefillAmount,
    this.prefillIsReceived,
    this.relatedGiftId,
    this.initialEventBookId,
    this.storageService,
    this.ledgerService,
  });

  @override
  State<AddRecordScreen> createState() => _AddRecordScreenState();
}

class _AddRecordScreenState extends State<AddRecordScreen> {
  late final AddRecordStorage _db;
  LedgerService get _ledger => widget.ledgerService ?? const LedgerService();
  bool get _usesLedger =>
      _db is _AddRecordStorageAdapter || widget.ledgerService != null;
  Gift? _linkedGift;
  bool _linkChoiceMade = false;
  final _duplicateDecisions = <String, bool>{};
  final AddRecordAssistService _addRecordAssistService =
      const AddRecordAssistService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _amount = '0';
  String _paymentMethod = 'unknown';
  Guest? _selectedGuest;
  bool _preparingSave = false;
  bool _isReceived = true;
  String _eventType = EventTypes.wedding;
  String _relationship = RelationshipTypes.friend;
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;
  List<Guest> _existingGuests = [];
  List<Guest> _filteredGuests = [];
  bool _showSuggestions = false;

  final LayerLink _nameLayerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _showNumpad = false; // 控制数字键盘显示状态
  final FocusNode _nameFocusNode = FocusNode(); // 添加 FocusNode
  int? _eventBookId;

  @override
  void initState() {
    super.initState();
    _db = widget.storageService ?? _AddRecordStorageAdapter(StorageService());
    _eventBookId = widget.initialEventBookId;
    _loadSettings();
    _loadGuests();
    _nameController.addListener(_onNameChanged);
    _nameFocusNode.addListener(_onFocusChanged);

    // 如果是编辑模式，初始化数据
    if (widget.editingGift != null) {
      _initializeEditMode();
    } else if (widget.prefillGuestName != null ||
        widget.prefillAmount != null) {
      // 预填模式（从清单页跳转）
      _initializePrefillMode();
    } else {
      _eventBookId = widget.initialEventBookId;
    }
  }

  void _initializePrefillMode() {
    setState(() {
      if (widget.prefillGuestName != null) {
        _nameController.text = widget.prefillGuestName!;
      }
      if (widget.prefillEventType != null) {
        _eventType = widget.prefillEventType!;
      }
      if (widget.prefillAmount != null) {
        _amount = formatMoney(widget.prefillAmount!);
      }
      if (widget.prefillIsReceived != null) {
        _isReceived = widget.prefillIsReceived!;
      }
    });
  }

  void _initializeEditMode() {
    final gift = widget.editingGift!;
    final guest = widget.editingGuest;

    setState(() {
      _amount = formatMoney(gift.amount);
      _paymentMethod = gift.paymentMethod;
      _isReceived = gift.isReceived;
      _eventType = gift.eventType;
      _eventBookId = gift.eventBookId;
      _selectedDate = gift.date;
      if (gift.note != null) {
        _noteController.text = gift.note!;
      }

      if (guest != null) {
        _nameController.text = guest.name;
        _relationship = guest.relationship;
        _selectedGuest = guest;
      }
    });
  }

  void _onFocusChanged() {
    if (!_nameFocusNode.hasFocus) {
      // 使用 addPostFrameCallback 替代 Future.delayed，避免竞态条件
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_nameFocusNode.hasFocus) {
          _hideOverlay();
        }
      });
    } else {
      // 获得焦点时，如果有内容则显示建议
      if (_nameController.text.isNotEmpty && _filteredGuests.isNotEmpty) {
        _showOverlay();
      }
    }
  }

  Future<void> _loadSettings() async {
    // 编辑/预填模式下，避免默认设置异步覆盖用户意图
    if (widget.editingGift != null || widget.prefillIsReceived != null) return;

    final defaultIsReceived = await AppSettingsService().getDefaultIsReceived();
    if (!mounted) return;

    setState(() {
      _isReceived = defaultIsReceived;
    });
  }

  Future<void> _loadGuests() async {
    try {
      final guests = await _db.getAllGuests();
      if (!mounted) return;
      _existingGuests = guests;
      final id = widget.prefillGuestId;
      if (id != null &&
          _selectedGuest == null &&
          _nameController.text == widget.prefillGuestName) {
        final matches = guests.where((guest) => guest.id == id);
        if (matches.isNotEmpty) {
          setState(() {
            _selectedGuest = matches.first;
            _relationship = matches.first.relationship;
          });
        }
      }
    } catch (_) {
      // 保存前重新读取并报告异常，避免加载失败被误认为没有同名联系人。
    }
  }

  Future<Guest?> _resolveIdentity(String name) async {
    if (_selectedGuest?.name == name) {
      return _selectedGuest!.copyWith(relationship: _relationship);
    }
    final guests = await _db.getAllGuests();
    if (!mounted) return null;
    if (widget.prefillGuestId != null && name == widget.prefillGuestName) {
      final selected =
          guests.where((guest) => guest.id == widget.prefillGuestId);
      if (selected.isEmpty) throw StateError('预选联系人已不存在，请重新选择');
      return selected.first;
    }
    final candidates = guests.where((guest) => guest.name == name).toList();
    if (candidates.isEmpty) {
      if (widget.editingGuest != null) {
        return widget.editingGuest!
            .copyWith(name: name, relationship: _relationship);
      }
      return Guest(
          name: name, relationship: _relationship, stableId: newStableId());
    }
    return chooseContactIdentity(context,
        name: name, candidates: candidates, relationship: _relationship);
  }

  void _onNameChanged() {
    if (_selectedGuest?.name != _nameController.text.trim()) {
      _selectedGuest = null;
      _clearLink();
    }
    final query = _nameController.text.trim().toLowerCase();
    if (query.isEmpty) {
      _hideOverlay();
      setState(() {
        _filteredGuests = [];
        _showSuggestions = false;
      });
    } else {
      _filteredGuests =
          _addRecordAssistService.filterGuests(_existingGuests, query);
      setState(() {
        _showSuggestions = _filteredGuests.isNotEmpty;
      });
      if (_showSuggestions && _nameFocusNode.hasFocus) {
        _showOverlay();
      } else {
        _hideOverlay();
      }
    }
  }

  void _showOverlay() {
    _hideOverlay();
    if (!SecurityService().isUnlocked.value) return;
    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hideOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  OverlayEntry _createOverlayEntry() {
    RenderBox renderBox = context.findRenderObject() as RenderBox;
    var size = renderBox.size;

    return OverlayEntry(
      builder: (context) => Positioned(
        width: size.width - 2 * AppTheme.spacingL - 40,
        child: CompositedTransformFollower(
          link: _nameLayerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 56), // 输入框高?+ 间距
          child: Material(
            elevation: 20,
            borderRadius: BorderRadius.circular(20),
            color: AppTheme.colors(context).surface,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 250),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: AppTheme.colors(context)
                          .primary
                          .withValues(alpha: 0.1)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10))
                  ]),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: _filteredGuests.length,
                  itemBuilder: (context, index) {
                    final g = _filteredGuests[index];
                    return ListTile(
                      leading: Icon(Icons.person_search_rounded,
                          color: AppTheme.colors(context).primary),
                      title: PrivacyAwareText(g.name,
                          mask: '联系人',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: PrivacyAwareText(contactIdentityDescription(g),
                          style: const TextStyle(fontSize: 12)),
                      onTap: () {
                        _selectGuest(g);
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _selectGuest(Guest guest) {
    setState(() {
      if (_selectedGuest?.id != guest.id) _clearLink();
      _nameController.text = guest.name;
      _relationship = guest.relationship;
      _selectedGuest = guest;
    });
    _hideOverlay();
    // 选择后可能需要收起键盘或者保持焦?
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _hideOverlay();
    _nameController.dispose();
    _noteController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  void _onDigitPressed(String digit) {
    setState(() {
      if (digit == '.') {
        if (!_amount.contains('.')) {
          _amount = _amount == '0' ? '0.' : '$_amount.';
        }
      } else {
        if (_amount == '0') {
          _amount = digit;
        } else {
          if (_amount.contains('.')) {
            final parts = _amount.split('.');
            if (parts[1].length < 2) {
              _amount += digit;
            }
          } else if (_amount.length < 8) {
            _amount += digit;
          }
        }
      }
    });
  }

  void _onDelete() {
    setState(() {
      if (_amount.length > 1) {
        _amount = _amount.substring(0, _amount.length - 1);
        if (_amount.endsWith('.')) {
          _amount = _amount.substring(0, _amount.length - 1);
        }
      } else {
        _amount = '0';
      }
    });
  }

  Future<void> _selectDate(BuildContext context) async {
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

  void _clearLink() {
    _linkedGift = null;
    _linkChoiceMade = false;
  }

  Future<bool> _selectLink(Guest contact,
      {bool onlyIfAvailable = false}) async {
    if (contact.id == null) {
      _clearLink();
      _linkChoiceMade = true;
      return true;
    }
    final pending = _isReceived
        ? await _db.getPendingReceipts()
        : await _db.getUnreturnedGifts();
    final candidates = _addRecordAssistService.findLinkCandidates(
        guestId: contact.id!,
        isReceived: _isReceived,
        eventType: _eventType,
        pendingGifts: pending);
    if (onlyIfAvailable && candidates.isEmpty) {
      if (_linkedGift != null ||
          (widget.relatedGiftId != null &&
              contact.id == widget.prefillGuestId &&
              _isReceived == widget.prefillIsReceived)) {
        throw StateError('预选往来已处理或不存在，请重新选择关联');
      }
      _linkChoiceMade = true;
      return true;
    }
    final books = <int, EventBook?>{};
    for (final id
        in candidates.map((g) => g.eventBookId).whereType<int>().toSet()) {
      books[id] = await _ledger.loadBook(id);
    }
    if (!mounted || !SecurityService().isUnlocked.value) return false;
    final choice = await showGiftLinkPicker(context,
        name: contact.name,
        candidates: candidates,
        books: books,
        selectedId: _linkedGift?.id ??
            (contact.id == widget.prefillGuestId &&
                    _isReceived == widget.prefillIsReceived
                ? widget.relatedGiftId
                : null));
    if (choice == null || !mounted || !SecurityService().isUnlocked.value) {
      return false;
    }
    setState(() {
      _linkedGift = choice.gift;
      _linkChoiceMade = true;
    });
    return true;
  }

  Future<void> _openLinkPicker() async {
    if (_preparingSave || _isSaving || !SecurityService().isUnlocked.value) {
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      CustomToast.show(context, '请先填写联系人', isError: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _preparingSave = true;
      _showNumpad = false;
    });
    try {
      final contact = await _resolveIdentity(name);
      if (contact == null || !mounted || !SecurityService().isUnlocked.value) {
        return;
      }
      setState(() {
        _selectedGuest = contact;
        _relationship = contact.relationship;
      });
      await _selectLink(contact);
    } catch (error) {
      if (mounted) CustomToast.show(context, '无法选择往来: $error', isError: true);
    } finally {
      if (mounted) setState(() => _preparingSave = false);
    }
  }

  Future<void> _saveRecord() async {
    if (!SecurityService().isUnlocked.value || _preparingSave || _isSaving) {
      return;
    }
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amount) ?? 0;
    final noteError = validateRecordNoteForSave(_noteController.text);
    final note = normalizeRecordNoteForSave(_noteController.text);
    if (name.isEmpty) {
      CustomToast.show(context, '请输入联系人姓名', isError: true);
      return;
    }
    if (!amount.isFinite || amount <= 0) {
      CustomToast.show(context, '请输入有效金额', isError: true);
      return;
    }
    if (noteError != null) {
      CustomToast.show(context, noteError, isError: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _showNumpad = false;
      _preparingSave = true;
    });
    try {
      final contact = await _resolveIdentity(name);
      if (contact == null || !mounted || !SecurityService().isUnlocked.value) {
        return;
      }
      final editing = widget.editingGift;
      if (editing?.relatedRecordId != null &&
          (contact.id != editing!.guestId ||
              _isReceived != editing.isReceived)) {
        throw StateError('此记录已关联还礼，联系人和收送方向需与关联保持一致');
      }
      setState(() {
        _selectedGuest = contact;
        _relationship = contact.relationship;
      });
      if (editing == null &&
          !_linkChoiceMade &&
          !await _selectLink(contact, onlyIfAvailable: true)) {
        return;
      }
      if (!mounted || !SecurityService().isUnlocked.value) return;
      final gift = editing?.copyWith(
            guestId: contact.id ?? 0,
            paymentMethod: _paymentMethod,
            amount: amount,
            isReceived: _isReceived,
            eventType: _eventType,
            eventBookId: _eventBookId,
            date: _selectedDate,
            note: note,
          ) ??
          Gift(
            guestId: contact.id ?? 0,
            paymentMethod: _paymentMethod,
            amount: amount,
            isReceived: _isReceived,
            eventType: _eventType,
            eventBookId: _eventBookId,
            date: _selectedDate,
            note: note,
            relatedRecordId: _linkedGift?.id,
            isReturned: _linkedGift != null,
          );
      final entries = [GiftEntry(gift: gift, guest: contact, lineNumber: 1)];
      final review = _usesLedger
          ? await _ledger.reviewEntries(entries, expectedRecords: [
              if (editing != null) editing,
              if (_linkedGift != null) _linkedGift!,
            ])
          : EntryReview(
              entries: entries,
              existing: const [],
              guard: const EntryWriteGuard());
      if (!mounted || !SecurityService().isUnlocked.value) return;
      if (review.duplicates({}).isNotEmpty) {
        final accepted = await showEntryReview(context, review,
            decisions: _duplicateDecisions);
        if (accepted == null ||
            accepted.isEmpty ||
            !mounted ||
            !SecurityService().isUnlocked.value) {
          return;
        }
      }
      final linked = _linkedGift;
      final confirmed = await showRecordSaveConfirmation(context,
          amount: _amount,
          name: contact.name,
          relationship: contact.relationship,
          date: DateFormat('yyyy-MM-dd').format(_selectedDate),
          isReceived: _isReceived,
          paymentMethod: _paymentMethod,
          note: note,
          linkedRecord: linked == null
              ? null
              : '${DateFormat('yyyy-MM-dd').format(linked.date)} · ${linked.eventType} · '
                  '${linked.isReceived ? '收礼' : '送礼'} ¥${formatMoney(linked.amount)}');
      if (confirmed == true && mounted && SecurityService().isUnlocked.value) {
        await _executeSave(gift, contact, review.guard);
      }
    } catch (error) {
      if (mounted) CustomToast.show(context, '核对未完成: $error', isError: true);
    } finally {
      if (mounted) setState(() => _preparingSave = false);
    }
  }

  Future<void> _executeSave(
      Gift gift, Guest guest, EntryWriteGuard guard) async {
    if (!SecurityService().isUnlocked.value) return;
    setState(() => _isSaving = true);
    try {
      if (_usesLedger) {
        if (widget.editingGift != null) {
          await _ledger.updateGiftWithGuest(gift, guest, guard: guard);
        } else {
          await _ledger.insertGiftEntries([gift], [guest], guard: guard);
        }
      } else if (widget.editingGift != null) {
        if (guest.id == null) throw StateError('此适配器不支持新建记录归属');
        await _db.updateGift(gift);
        if (widget.editingGuest?.name != guest.name ||
            widget.editingGuest?.relationship != guest.relationship) {
          await _db.updateGuest(guest);
        }
      } else {
        await _db.saveGiftWithGuest(gift, guest);
        if (gift.relatedRecordId != null) {
          await _db.updateReturnStatus(gift.relatedRecordId!, isReturned: true);
        }
      }
      if (mounted) {
        CustomToast.show(context, widget.editingGift == null ? '保存成功' : '更新成功');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) CustomToast.show(context, '保存失败: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PrivacyGuard(
      onLocked: _hideOverlay,
      child: AbsorbPointer(
          absorbing: _preparingSave || _isSaving,
          child: AddRecordForm(
            amount: _amount,
            paymentMethod: _paymentMethod,
            selectedContactLabel: _selectedGuest == null
                ? null
                : (_selectedGuest!.id == null
                    ? '新联系人 · 保存后建立档案'
                    : '已选联系人 · ${contactIdentityDescription(_selectedGuest!)}'),
            onPaymentChanged: (value) => setState(() => _paymentMethod = value),
            linkField: widget.editingGift != null
                ? null
                : Material(
                    color: AppTheme.colors(context).background,
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      key: const ValueKey('record-link-field'),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      leading: Icon(Icons.link_rounded,
                          color: AppTheme.colors(context).primary),
                      title: const Text('关联往来'),
                      subtitle: Text(_linkedGift == null
                          ? (_linkChoiceMade
                              ? '独立记录'
                              : '选择要对应的${_isReceived ? '送礼' : '收礼'}')
                          : '${_linkedGift!.eventType} · ¥${formatMoney(_linkedGift!.amount)} · ${DateFormat('yyyy-MM-dd').format(_linkedGift!.date)}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _openLinkPicker,
                    ),
                  ),
            isReceived: _isReceived,
            eventType: _eventType,
            relationship: _relationship,
            selectedDate: _selectedDate,
            isSaving: _isSaving,
            showNumpad: _showNumpad,
            nameController: _nameController,
            noteController: _noteController,
            nameFocusNode: _nameFocusNode,
            nameLayerLink: _nameLayerLink,
            onAmountChanged: (value) => setState(() => _amount = value),
            onReceivedChanged: (value) => setState(() {
              _isReceived = value;
              _clearLink();
            }),
            onEventTypeChanged: (value) => setState(() => _eventType = value),
            onRelationshipChanged: (value) =>
                setState(() => _relationship = value),
            onNumpadVisibilityChanged: (value) =>
                setState(() => _showNumpad = value),
            onSelectDate: () => _selectDate(context),
            onSave: _saveRecord,
            onDigitPressed: _onDigitPressed,
            onDelete: _onDelete,
          )),
    );
  }
}
