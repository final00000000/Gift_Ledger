import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/widgets/attachments/attachment_picker.dart';

class _Picker extends FilePicker {
  FileType? lastType;
  List<String>? lastExtensions;
  FilePickerResult? result;
  PlatformException? error;
  @override
  Future<FilePickerResult?> pickFiles(
      {String? dialogTitle,
      String? initialDirectory,
      FileType type = FileType.any,
      List<String>? allowedExtensions,
      Function(FilePickerStatus)? onFileLoading,
      bool allowCompression = true,
      int compressionQuality = 30,
      bool allowMultiple = false,
      bool withData = false,
      bool withReadStream = false,
      bool lockParentWindow = false,
      bool readSequential = false}) async {
    lastType = type;
    lastExtensions = allowedExtensions;
    if (error != null) throw error!;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Picker picker;
  setUp(() {
    picker = _Picker();
    FilePicker.platform = picker;
  });

  test('相册走图片选择器，文件入口保留扩展名过滤', () async {
    picker.result = FilePickerResult([
      PlatformFile(
          name: 'receipt.jpg',
          size: 3,
          readStream: Stream.value([255, 216, 255]))
    ]);
    expect(await pickReceiptImageFromSource(fromPhotos: true), [255, 216, 255]);
    expect(picker.lastType, FileType.image);
    expect(picker.lastExtensions, isNull);
    picker.result = null;
    await pickReceiptImageFromSource(fromPhotos: false);
    expect(picker.lastType, FileType.custom);
    expect(picker.lastExtensions, contains('webp'));
  });

  test('取消选择正常返回，权限失败有可操作提示', () async {
    expect(await pickReceiptImageFromSource(fromPhotos: true), isNull);
    picker.error = PlatformException(code: 'photo_access_denied');
    await expectLater(
        pickReceiptImageFromSource(fromPhotos: true),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('系统设置'))));
  });

  test('拒绝空流和实际超过限制的图片', () async {
    picker.result = FilePickerResult([
      PlatformFile(
          name: 'empty.png', size: 1, readStream: Stream.value(<int>[]))
    ]);
    await expectLater(
        pickReceiptImageFromSource(fromPhotos: true), throwsFormatException);
    picker.result = FilePickerResult([
      PlatformFile(
          name: 'huge.png', size: 1, bytes: Uint8List(10 * 1024 * 1024 + 1))
    ]);
    await expectLater(
        pickReceiptImageFromSource(fromPhotos: false), throwsFormatException);
  });
}
