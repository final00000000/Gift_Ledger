import 'web_indexed_storage_stub.dart'
    if (dart.library.js_interop) 'web_indexed_storage_browser.dart' as backend;
import 'web_indexed_storage_api.dart';
export 'web_indexed_storage_api.dart';

WebIndexedLedgerStorage createWebIndexedLedgerStorage() =>
    backend.createWebIndexedLedgerStorage();
