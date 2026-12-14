import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/gift.dart';
import '../services/attachments/attachment_store.dart';
import '../services/ledger/ledger_service.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import '../widgets/attachments/attachment_picker.dart';
import '../widgets/attachments/receipt_image.dart';
import '../widgets/privacy/privacy_guard.dart';
import '../widgets/ledger/ledger_design.dart';
import '../widgets/ledger/ledger_primitives.dart';
import '../widgets/attachments/receipt_gallery.dart';

class RecordAttachmentsScreen extends StatefulWidget {
  const RecordAttachmentsScreen(
      {super.key,
      required this.giftId,
      this.service,
      this.attachmentStore,
      this.onChanged});

  final int giftId;
  final LedgerService? service;
  final AttachmentStore? attachmentStore;
  final VoidCallback? onChanged;

  @override
  State<RecordAttachmentsScreen> createState() =>
      _RecordAttachmentsScreenState();
}

class _RecordAttachmentsScreenState extends State<RecordAttachmentsScreen> {
  late final _ledger = widget.service ?? const LedgerService();
  late final _store = widget.attachmentStore ?? AttachmentStore();
  Gift? _gift;
  List<String> _ids = [];
  bool _closed = false;
  bool _loading = true;
  bool _busy = false;
  bool _discarding = false;
  String? _error;

  bool get _dirty => _gift != null && !listEquals(_ids, _gift!.attachmentIds);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gift = await _ledger.loadGift(widget.giftId);
      if (gift == null) throw const FormatException('这笔记录已不存在');
      final book = gift.eventBookId == null
          ? null
          : await _ledger.loadBook(gift.eventBookId!);
      if (!mounted) return;
      setState(() {
        _gift = gift;
        _ids = List.of(gift.attachmentIds);
        _closed = book?.isClosed ?? false;
        _loading = false;
      });
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _busy = false;
      _error = error is FormatException
          ? error.message.toString()
          : '操作未完成，请稍后重试；原有凭证不受影响';
    });
  }

  Future<void> _add() async {
    if (_busy || _closed || !SecurityService().isUnlocked.value) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await pickReceiptImage(context);
      if (bytes != null && mounted) {
        if (!await SecurityService().ensureUnlocked(context) || !mounted) {
          return;
        }
        final id = await _store.addImage(bytes);
        if (!mounted) return;
        if (_ids.contains(id)) {
          setState(() => _error = '这张图片已经在凭证中');
        } else {
          setState(() => _ids = [..._ids, id]);
        }
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || !_dirty || !SecurityService().isUnlocked.value) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // 提交前重新读取，避免覆盖另一个页面已经修改的凭证。
      final latest = await _ledger.loadGift(widget.giftId);
      if (latest == null ||
          !listEquals(latest.attachmentIds, _gift!.attachmentIds)) {
        throw const FormatException('这笔记录的凭证已更新，请返回后重新打开');
      }
      if (!SecurityService().isUnlocked.value) return;
      await _ledger.saveGiftAttachments(widget.giftId, List.of(_ids),
          expectedIds: _gift!.attachmentIds);
      if (!mounted) return;
      widget.onChanged?.call();
      setState(() => _gift = latest.copyWith(attachmentIds: List.of(_ids)));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('凭证已保存')));
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(String id) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AppDialog(
              title: const Text('移除此凭证？'),
              content: const Text('点击“保存凭证”后生效，原始图片和已有备份不会被删除。'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('取消')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('移除')),
              ],
            ));
    if (confirmed == true && mounted && SecurityService().isUnlocked.value) {
      setState(() => _ids = _ids.where((item) => item != id).toList());
    }
  }

  Future<void> _preview(String id) async {
    if (!SecurityService().isUnlocked.value) return;
    await showDialog<void>(
        context: context,
        builder: (context) => Dialog.fullscreen(
              child: Scaffold(
                appBar: AppBar(title: const Text('凭证预览')),
                body: Center(
                    child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: ReceiptImage(id: id, store: _store, original: true),
                )),
              ),
            ));
  }

  Future<void> _leave() async {
    if (_busy) return;
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AppDialog(
              title: const Text('尚有未保存的凭证'),
              content: const Text('返回将放弃本次选择和移除操作。'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('继续编辑')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('放弃并返回')),
              ],
            ));
    if (discard == true && mounted) {
      setState(() => _discarding = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PrivacyGuard(
        child: PopScope(
          canPop: _discarding || (!_dirty && !_busy),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _leave();
          },
          child: Scaffold(
            backgroundColor: LedgerColors.of(context).paper,
            appBar: AppBar(
              title: const Text('凭证档案'),
              backgroundColor: LedgerColors.of(context).paper,
              leading: IconButton(
                  tooltip: '返回',
                  onPressed: _leave,
                  icon: const Icon(Icons.arrow_back_rounded)),
            ),
            body: _loading
                ? const Center(child: CircularProgressIndicator())
                : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (_error != null)
                              LedgerNoticeBanner(
                                  message: _error!,
                                  tone: LedgerNoticeTone.error),
                            if (_gift == null)
                              OutlinedButton(
                                  onPressed: _load, child: const Text('重新加载'))
                            else
                              LayoutBuilder(builder: (context, constraints) {
                                final contextCard = ReceiptContextCard(
                                    gift: _gift!, closed: _closed);
                                return constraints.maxWidth >= 800
                                    ? Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                            SizedBox(
                                                width: 300, child: contextCard),
                                            const SizedBox(width: 28),
                                            Expanded(child: _gallery()),
                                          ])
                                    : Column(children: [
                                        contextCard,
                                        const SizedBox(height: 28),
                                        _gallery()
                                      ]);
                              }),
                          ]),
                    )),
            bottomNavigationBar: _closed ||
                    _gift == null ||
                    (_ids.isEmpty && !_dirty)
                ? null
                : LedgerBottomBar(
                    caption: Row(children: [
                      Icon(
                          _dirty
                              ? Icons.edit_outlined
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                          color: _dirty
                              ? LedgerColors.of(context).red
                              : LedgerColors.of(context).green),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(_dirty ? '有更改尚未保存' : '所有凭证已保存',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: LedgerColors.of(context).muted))),
                    ]),
                    child: FilledButton.icon(
                      onPressed: _busy || !_dirty ? null : _save,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check_rounded, size: 20),
                      label: Text(_busy ? '正在处理…' : '保存凭证'),
                    ),
                  ),
          ),
        ),
      );

  Widget _gallery() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LedgerSectionHeading(
              title: '图片凭证',
              trailing: Text('${_ids.length} / 6',
                  style: TextStyle(
                      fontFeatures: ledgerTabularFigures,
                      fontSize: 14,
                      color: LedgerColors.of(context).muted))),
          const SizedBox(height: 16),
          if (_ids.isEmpty)
            ReceiptEmptyState(readOnly: _closed, onAdd: _busy ? null : _add)
          else
            LayoutBuilder(builder: (context, constraints) {
              final minWidth = MediaQuery.textScalerOf(context)
                  .scale(120)
                  .clamp(156.0, 240.0);
              final columns =
                  (constraints.maxWidth / minWidth).floor().clamp(1, 3);
              final width =
                  (constraints.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(spacing: 12, runSpacing: 12, children: [
                for (var index = 0; index < _ids.length; index++)
                  SizedBox(
                      width: width,
                      height: width * 1.12 + 49,
                      child: ReceiptGalleryTile(
                          id: _ids[index],
                          store: _store,
                          index: index,
                          saved: _gift!.attachmentIds.contains(_ids[index]),
                          onPreview: () => _preview(_ids[index]),
                          onRemove: _closed || _busy
                              ? null
                              : () => _remove(_ids[index]))),
              ]);
            }),
          if (_ids.isNotEmpty &&
              !_closed &&
              _ids.length < attachmentMaxPerRecord) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
                onPressed: _busy ? null : _add,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 50),
                    shape: ledgerButtonShape,
                    side: BorderSide(color: LedgerColors.of(context).line)),
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: const Text('选择图片')),
          ],
          const SizedBox(height: 16),
          if (_closed)
            const LedgerNoticeBanner(
                message: '此活动已封账，凭证仅供查看。',
                icon: Icons.lock_outline_rounded,
                tone: LedgerNoticeTone.success)
          else
            Text('最多 6 张 · 每张不超过 10 MB\n支持 JPG、PNG、WebP，点击图片查看原图。',
                style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: LedgerColors.of(context).muted)),
          const SizedBox(height: 12),
        ],
      );
}
