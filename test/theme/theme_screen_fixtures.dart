import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gift_ledger/screens/about_app_screen.dart';
import 'package:gift_ledger/screens/add_record_screen.dart';
import 'package:gift_ledger/screens/backup_restore_screen.dart';
import 'package:gift_ledger/screens/batch_add_screen.dart';
import 'package:gift_ledger/screens/contact_detail_screen.dart';
import 'package:gift_ledger/screens/contacts_screen.dart';
import 'package:gift_ledger/screens/dashboard_screen.dart';
import 'package:gift_ledger/screens/event_book_detail_screen.dart';
import 'package:gift_ledger/screens/event_book_list_screen.dart';
import 'package:gift_ledger/screens/event_reconciliation_screen.dart';
import 'package:gift_ledger/screens/paste_import_screen.dart';
import 'package:gift_ledger/screens/pending_list_screen.dart';
import 'package:gift_ledger/screens/record_attachments_screen.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/screens/settings_screen.dart';
import 'package:gift_ledger/screens/statistics_screen.dart';
import 'package:gift_ledger/screens/template_settings_screen.dart';
import 'package:gift_ledger/widgets/contacts/contact_merge_page.dart';
import 'package:gift_ledger/models/event_book.dart';
import 'package:gift_ledger/services/storage_service.dart';

import '../../tool/preview/ledger_fixture.dart';
import '../app_critical_flows_test.dart' as fixtures;

/// 全部数据来自内存夹具，不打开用户数据库或提交业务写入。
Map<String, Widget Function()> themeScreenFactories() {
  final ledger = LedgerPreviewService();
  return {
    'dashboard': () => DashboardScreen(
          previewData: DashboardPreviewData(
            totalReceived: 3600,
            totalSent: 800,
            recentGifts: ledger.gifts.take(3).toList(),
            guestMap: {for (final guest in ledger.contacts) guest.id!: guest},
            pendingCount: 2,
          ),
        ),
    'statistics': () => StatisticsScreen(
        storageService: fixtures.FakeStatisticsStorageService(
            gifts: ledger.gifts, guests: ledger.contacts)),
    'settings': () => SettingsScreen(
          initialAppVersion: '1.4.0',
          storageService: fixtures.FakeSettingsStorageService(),
          templateService: fixtures.FakeTemplateService(),
          notificationService: fixtures.FakeNotificationService(),
          securityService: fixtures.FakeSettingsSecurityService(),
        ),
    'record-list': () => RecordListScreen(
        storageService: fixtures.FakeRecordListStorageService(
            gifts: ledger.gifts, guests: ledger.contacts)),
    'add-record': () =>
        AddRecordScreen(storageService: fixtures.RecordingAddRecordStorage()),
    'batch-add': () =>
        BatchAddScreen(eventBook: ledger.book, ledgerService: ledger),
    'pending-list': () => PendingListScreen(
        storageService: fixtures.FakePendingListStorageService(
            unreturnedGifts: ledger.gifts,
            pendingReceipts: const [],
            guests: ledger.contacts)),
    'event-book-detail': () =>
        EventBookDetailScreen(eventBook: ledger.book, service: ledger),
    'event-book-list': () =>
        EventBookListScreen(storageService: _EventBookPreviewStorage(ledger)),
    'event-reconciliation': () =>
        EventReconciliationScreen(eventBook: ledger.book, service: ledger),
    'contacts': () => ContactsScreen(service: ledger),
    'contact-detail': () =>
        ContactDetailScreen(contact: ledger.contacts.first, service: ledger),
    'paste-import': () => PasteImportScreen(
        eventBook: ledger.book,
        onSubmit: (_) async {
          throw StateError('主题冒烟测试不得提交业务数据');
        }),
    'record-attachments': () => RecordAttachmentsScreen(
        giftId: 1,
        service: ledger,
        attachmentStore: ReceiptPreviewStore(const {})),
    'backup-restore': () => BackupRestoreScreen(
        service: BackupPreviewService(ledger.backupPlan),
        initialBytes: Uint8List(0)),
    'template-settings': () => const TemplateSettingsScreen(),
    'about-app': () => const AboutAppScreen(currentVersion: '1.4.0'),
    'contact-merge': () =>
        ContactMergePage(source: ledger.contacts.first, service: ledger),
  };
}

class _EventBookPreviewStorage extends ChangeNotifier
    implements StorageService {
  _EventBookPreviewStorage(this.ledger);
  final LedgerPreviewService ledger;

  @override
  Future<List<EventBook>> getAllEventBooks() => ledger.loadBooks();

  @override
  Future<Map<int, int>> getEventBookGiftCounts(List<int> ids) async => {
        for (final id in ids)
          id: ledger.gifts.where((gift) => gift.eventBookId == id).length,
      };

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('主题预览未实现写入：${invocation.memberName}');
}
