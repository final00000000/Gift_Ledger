import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/services/database_service_native.dart';
import 'package:gift_ledger/services/ledger/ledger_service.dart';
import 'package:gift_ledger/services/ledger/ledger_snapshot.dart';
import 'package:gift_ledger/services/storage_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Gift _gift(double amount) => Gift(
      guestId: 0,
      amount: amount,
      isReceived: true,
      eventType: '婚礼',
      date: DateTime(2026, 1, 2),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory databaseDirectory;
  late Database database;
  late int notifications;
  void onChanged() => notifications++;
  const ledger = LedgerService();

  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    databaseDirectory =
        await Directory.systemTemp.createTemp('gift_ledger_notifications_');
    await databaseFactory.setDatabasesPath(databaseDirectory.path);
    // 使用真实领域入口与建表流程，数据库仅位于本测试的随机临时目录。
    database = await nativeDb.database;
    expect(await File(database.path).parent.resolveSymbolicLinks(),
        await databaseDirectory.resolveSymbolicLinks());
    notifications = 0;
    StorageService().addListener(onChanged);
  });

  tearDown(() async {
    StorageService().removeListener(onChanged);
    await database.close();
    // 只删除本测试创建的临时目录。
    await databaseDirectory.delete(recursive: true);
  });

  test('批量事务成功后只发送一次数据变更通知', () async {
    final guest =
        Guest(name: '张三', relationship: '朋友', stableId: 'notification-contact');
    final count = await ledger.insertGiftEntries(
        [_gift(100), _gift(200), _gift(300)], [guest, guest, guest]);
    await Future<void>.delayed(Duration.zero);

    expect(count, 3);
    expect(notifications, 1);
    expect(await ledger.loadContacts(), hasLength(1));
    expect(await nativeDb.getAllGifts(), hasLength(3));
  });

  test('批量事务中途失败后回滚且不发送数据变更通知', () async {
    final before = snapshotDigest(await ledger.exportSnapshot());
    final guests = [
      Guest(name: '甲', relationship: '朋友'),
      Guest(name: '乙', relationship: '朋友'),
    ];
    await expectLater(ledger.insertGiftEntries([_gift(100), _gift(-1)], guests),
        throwsFormatException);
    await Future<void>.delayed(Duration.zero);

    expect(notifications, 0);
    expect(snapshotDigest(await ledger.exportSnapshot()), before);
  });
}
