import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// file_picker 8 的 Web 实现没有 saveFile，浏览器直接下载生成的数据。
String downloadExport(Uint8List bytes, String fileName) {
  final mimeType = fileName.endsWith('.json')
      ? 'application/json'
      : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body!.appendChild(anchor);
  anchor.click();
  anchor.remove();
  // 给浏览器读取 Blob 的时间；不等待下载完成，也不误报文件已写入磁盘。
  Future<void>.delayed(
      const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return '已开始下载：$fileName';
}
