import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/attachments/attachment_store.dart';

class MemoryAttachmentBackend implements AttachmentBackend {
  final blobs = <String, Uint8List>{};
  int writes = 0;

  @override
  Future<Uint8List?> read(String id, {bool thumbnail = false}) async =>
      blobs['$id:$thumbnail'];

  @override
  Future<void> write(String id, Uint8List bytes,
      {bool thumbnail = false}) async {
    writes++;
    blobs['$id:$thumbnail'] = Uint8List.fromList(bytes);
  }
}

Future<Uint8List> receiptFixture() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 8, 4),
      ui.Paint()..color = const ui.Color(0xFFC62828));
  final picture = recorder.endRecording();
  final image = await picture.toImage(8, 4);
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  testWidgets('图片内容寻址去重，缩略图与完整备份往返一致', (tester) async {
    await tester.runAsync(() async {
      final source = AttachmentStore(backend: MemoryAttachmentBackend());
      final image = await receiptFixture();
      final id = await source.addImage(image);
      expect(await source.addImage(image), id);
      expect(await source.loadThumbnail(id), isNotEmpty);
      final exported = await source.exportEntries([id, id]);
      expect(exported.length, 1);
      expect(exported[id]['mimeType'], 'image/png');

      final restored = AttachmentStore(backend: MemoryAttachmentBackend());
      await restored.validateEntries(exported);
      final stage = await restored.stageImportEntries(exported);
      await stage.commit();
      expect(await restored.loadOriginal(id), orderedEquals(image));
    });
  });

  testWidgets('错误校验值和路径标识在预检阶段拒绝且零写入', (tester) async {
    await tester.runAsync(() async {
      final backend = MemoryAttachmentBackend();
      final store = AttachmentStore(backend: backend);
      final invalid = {
        'a_${List.filled(64, '0').join()}': {
          'mimeType': 'image/png',
          'bytesBase64': base64Encode(await receiptFixture()),
          'sha256': List.filled(64, '0').join(),
        }
      };
      await expectLater(
          store.stageImportEntries(invalid), throwsFormatException);
      await expectLater(
          store.loadOriginal('../receipt'), throwsFormatException);
      expect(backend.writes, 0);
    });
  });

  testWidgets('损坏伪装图片与超大图片拒绝，现存凭证不受影响', (tester) async {
    await tester.runAsync(() async {
      final backend = MemoryAttachmentBackend();
      final store = AttachmentStore(backend: backend);
      final image = await receiptFixture();
      final id = await store.addImage(image);
      final before = backend.writes;
      await expectLater(
          store.addImage(
              Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0])),
          throwsFormatException);
      await expectLater(store.addImage(Uint8List(attachmentMaxBytes + 1)),
          throwsFormatException);
      expect(backend.writes, before);
      expect(await store.loadOriginal(id), orderedEquals(image));
    });
  });

  testWidgets('失败回滚不删除已有或可能共享的不可变凭证', (tester) async {
    await tester.runAsync(() async {
      final store = AttachmentStore(backend: MemoryAttachmentBackend());
      final image = await receiptFixture();
      final id = await store.addImage(image);
      final exported = await store.exportEntries([id]);
      final stage = await store.stageImportEntries(exported);
      await stage.rollback();
      expect(await store.loadOriginal(id), orderedEquals(image));
      expect((await store.exportEntries([id])).keys, contains(id));
    });
  });

  testWidgets('同ID可信备份修复损坏原图和缩略图且缺损检查不写入', (tester) async {
    await tester.runAsync(() async {
      final backend = MemoryAttachmentBackend();
      final store = AttachmentStore(backend: backend);
      final image = await receiptFixture();
      final id = await store.addImage(image);
      final backup = await store.exportEntries([id]);
      backend.blobs['$id:false'] = Uint8List.fromList([1, 2, 3]);
      backend.blobs['$id:true'] = Uint8List.fromList([4]);
      final writes = backend.writes;
      expect(await store.missingOrDamagedIds([id, id]), {id});
      expect(backend.writes, writes);
      await (await store.stageImportEntries(backup)).commit();
      expect(await store.loadOriginal(id), orderedEquals(image));
      expect(await store.loadThumbnail(id), isNot(orderedEquals([4])));
      expect(await store.missingOrDamagedIds([id]), isEmpty);
      backend.blobs['$id:true'] = Uint8List.fromList([4]);
      expect(await store.missingOrDamagedIds([id]), {id});
      await (await store.stageImportEntries(backup)).commit();
      expect(await store.missingOrDamagedIds([id]), isEmpty);
    });
  });

  testWidgets('非法备份不得用修复路径覆盖已有原图', (tester) async {
    await tester.runAsync(() async {
      final backend = MemoryAttachmentBackend();
      final store = AttachmentStore(backend: backend);
      final image = await receiptFixture();
      final id = await store.addImage(image);
      final backup = await store.exportEntries([id]);
      (backup[id] as Map<String, dynamic>)['bytesBase64'] =
          base64Encode([0, 1]);
      final writes = backend.writes;
      await expectLater(
          store.stageImportEntries(backup), throwsFormatException);
      expect(backend.writes, writes);
      expect(await store.loadOriginal(id), orderedEquals(image));
    });
  });
}
