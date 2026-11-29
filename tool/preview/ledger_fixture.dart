import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/backup/backup_plan.dart';
import 'package:gift_ledger/services/backup/backup_planner.dart';
import 'package:gift_ledger/services/backup/backup_service.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/attachments/attachment_store.dart';

/// 页面截图专用虚构数据；此服务不访问数据库或写入用户文件。
class LedgerPreviewService extends LedgerService {
  LedgerPreviewService({this.receiptIds = const [], this.closed = false});
  final List<String> receiptIds;
  final bool closed;
  final contacts = [
    Guest(
      id: 1,
      stableId: 'preview-person-1',
      name: '林知秋',
      relationship: '朋友',
      aliases: const ['知秋', '大学室友'],
      note: '从毕业到成家，记下每一次心意。',
    ),
    Guest(
      id: 2,
      stableId: 'preview-person-2',
      name: '周明远',
      relationship: '亲戚',
      aliases: const ['大舅'],
      note: '母亲这边的亲人',
    ),
    Guest(
      id: 3,
      stableId: 'preview-person-3',
      name: '周明远',
      relationship: '同事',
      aliases: const ['老周'],
      note: '设计组 · 同名独立档案',
    ),
    Guest(
      id: 4,
      stableId: 'preview-person-4',
      name: '陈予安',
      relationship: '同学',
      aliases: const ['高中同桌'],
    ),
    Guest(
      id: 5,
      stableId: 'preview-person-5',
      name: '许清禾',
      relationship: '朋友',
      aliases: const ['清禾'],
    ),
    Guest(
      id: 6,
      stableId: 'preview-person-6',
      name: '沈一舟',
      relationship: '邻居',
    ),
  ];

  final book = EventBook(
    id: 1,
    stableId: 'preview-book-1',
    name: '知秋与予安 · 新婚礼簿',
    type: '婚礼',
    date: DateTime(2026, 10, 18),
    createdAt: DateTime(2026, 10, 17),
    note: '把这一天的心意，好好收藏。',
  );

  late final gifts = [
    _gift(1, 1, 1000, DateTime(2026, 10, 18), '婚礼', 'wechat',
        note: '新婚快乐，岁岁常相见'),
    _gift(2, 2, 2000, DateTime(2026, 10, 18), '婚礼', 'cash', note: '现场红包'),
    _gift(3, 3, 600, DateTime(2026, 10, 18), '婚礼', 'wechat'),
    _gift(4, 1, 800, DateTime(2025, 6, 8), '乔迁', 'wechat',
        received: false, note: '愿新家装满欢喜', inBook: false),
    _gift(5, 1, 500, DateTime(2024, 2, 16), '生日', 'cash',
        note: '二月生日的心意', inBook: false),
  ];

  Gift _gift(int id, int guestId, double amount, DateTime date, String event,
      String payment,
      {bool received = true, String? note, bool inBook = true}) {
    return Gift(
      id: id,
      stableId: 'preview-gift-$id',
      guestId: guestId,
      amount: amount,
      isReceived: received,
      eventType: event,
      eventBookId: inBook ? 1 : null,
      date: date,
      paymentMethod: payment,
      note: note,
      attachmentIds: id == 1 ? receiptIds : const [],
    );
  }

  @override
  Future<List<Guest>> loadContacts() async => contacts;

  @override
  Future<List<Gift>> loadGiftsByGuest(int id) async =>
      gifts.where((gift) => gift.guestId == id).toList();

  @override
  Future<EventBook?> loadBook(int id) async =>
      id == book.id ? book.copyWith(isClosed: closed) : null;

  @override
  Future<Gift?> loadGift(int id) async =>
      gifts.where((gift) => gift.id == id).firstOrNull;

  @override
  Future<List<EventBook>> loadBooks() async => [book];

  @override
  Future<List<Gift>> loadBookGifts(int id) async =>
      gifts.where((gift) => gift.eventBookId == id).toList();

  BackupPlan get backupPlan => const BackupPlanner().preview(
        utf8.encode(jsonEncode({
          'version': 3,
          'exportDate': '2026-11-29T09:30:00.000',
          'guests': contacts.map((guest) => guest.toMap()).toList(),
          'eventBooks': [book.toMap()],
          'gifts': gifts.map((gift) => gift.toMap()).toList(),
        })),
        {'version': 3, 'guests': [], 'eventBooks': [], 'gifts': []},
      );
}

class BackupPreviewService extends BackupService {
  BackupPreviewService(this.plan, {this.allowSimulatedApply = false});
  final BackupPlan plan;
  final bool allowSimulatedApply;
  int simulatedWrites = 0;

  @override
  Future<BackupPlan> preview(Uint8List bytes) async => plan;

  @override
  Future<BackupApplyResult> apply(BackupPlan plan,
      {bool acknowledgeSameNames = false}) async {
    if (!allowSimulatedApply) {
      throw UnsupportedError('截图预览禁止执行恢复写入');
    }
    simulatedWrites++;
    return BackupApplyResult('memory:visual-snapshot', plan);
  }
}

/// 演示图片仅存在内存中，不读取用户图片、数据库或私有存储。
class ReceiptPreviewStore extends AttachmentStore {
  ReceiptPreviewStore(this.images) : super(backend: _UnusedPreviewBackend());
  final Map<String, Uint8List> images;
  List<String> get ids => images.keys.toList(growable: false);

  @override
  Future<Uint8List> loadThumbnail(String id) async => images[id]!;
  @override
  Future<Uint8List> loadOriginal(String id) async => images[id]!;
}

class _UnusedPreviewBackend implements AttachmentBackend {
  @override
  Future<Uint8List?> read(String id, {bool thumbnail = false}) async => null;
  @override
  Future<void> write(String id, Uint8List bytes,
      {bool thumbnail = false}) async {
    throw UnsupportedError('页面截图禁止写入凭证');
  }
}

Future<ReceiptPreviewStore> createPreviewReceipts(String fontFamily) async {
  final images = <String, Uint8List>{};
  for (final paper in [false, true]) {
    final bytes = await _drawReceipt(fontFamily, paper);
    images['a_${sha256.convert(bytes)}'] = bytes;
  }
  return ReceiptPreviewStore(images);
}

Future<Uint8List> _drawReceipt(String fontFamily, bool paper) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final ink = ui.Color(paper ? 0xFF49382E : 0xFF214E3A);
  canvas.drawColor(ui.Color(paper ? 0xFFF6ECDC : 0xFFF0F7F1), ui.BlendMode.src);
  final surface = ui.Paint()..color = const ui.Color(0xFFFFFDFC);
  canvas.drawRRect(
      ui.RRect.fromRectAndRadius(const ui.Rect.fromLTWH(28, 28, 424, 584),
          const ui.Radius.circular(16)),
      surface);
  void label(String text, double y, double size, {bool bold = false}) {
    final paragraph = (ui.ParagraphBuilder(ui.ParagraphStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: bold ? ui.FontWeight.w600 : ui.FontWeight.w400,
      textAlign: ui.TextAlign.center,
    ))
          ..pushStyle(ui.TextStyle(color: ink))
          ..addText(text))
        .build()
      ..layout(const ui.ParagraphConstraints(width: 384));
    canvas.drawParagraph(paragraph, ui.Offset(48, y));
  }

  label(paper ? '礼簿摘录' : '转账凭证', 76, 28, bold: true);
  canvas.drawLine(const ui.Offset(64, 134), const ui.Offset(416, 134),
      ui.Paint()..color = const ui.Color(0xFFDCD6CA));
  label('林知秋 · 婚礼随礼', 174, 23);
  label('¥ 1,000.00', 242, 44, bold: true);
  label(paper ? '现金收礼 · 已登记' : '转账已收款', 332, 24);
  label('2026.10.18  12:08', 392, 21);
  label('演示凭证 · 非真实交易', 514, 19);
  final picture = recorder.endRecording();
  final image = await picture.toImage(480, 640);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) throw StateError('演示凭证生成失败');
    return bytes.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
