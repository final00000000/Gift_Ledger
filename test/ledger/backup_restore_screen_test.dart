import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/screens/backup_restore_screen.dart';
import 'package:gift_ledger/services/backup/backup_plan.dart';
import 'package:gift_ledger/services/backup/backup_planner.dart';
import 'package:gift_ledger/services/backup/backup_service.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'backup_planner_test.dart' show emptyBackup, sampleBackup;

class PreviewService extends BackupService {
  PreviewService(this.plan);
  final BackupPlan plan;
  int writes = 0;
  @override
  Future<BackupPlan> preview(Uint8List bytes) async => plan;
  @override
  Future<BackupApplyResult> apply(BackupPlan plan,
      {bool acknowledgeSameNames = false}) async {
    writes++;
    return BackupApplyResult('memory:snapshot', plan);
  }
}

void main() {
  setUp(SecurityService().unlock);
  tearDown(SecurityService().lock);

  testWidgets('恢复预览在窄屏大字可用，确认前不写入，重锁遮挡', (tester) async {
    tester.view.physicalSize = const Size(320, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final plan = const BackupPlanner()
        .preview(utf8.encode(jsonEncode(sampleBackup())), emptyBackup());
    final service = PreviewService(plan);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!),
      home: BackupRestoreScreen(service: service, initialBytes: Uint8List(0)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('核对恢复内容'), findsOneWidget);
    expect(service.writes, 0);
    expect(tester.takeException(), isNull);
    SecurityService().lock();
    await tester.pump();
    expect(find.text('新增往来'), findsNothing);
    SecurityService().unlock();
    await tester.pumpAndSettle();
    final apply = find.byKey(const ValueKey('backup-apply'));
    await tester.scrollUntilVisible(apply, 350);
    await Scrollable.ensureVisible(tester.element(apply), alignment: .5);
    await tester.pumpAndSettle();
    expect(apply.hitTestable(), findsOneWidget);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(service.writes, 1);
    expect(find.text('完成，返回礼簿'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无效关联使恢复按钮不可用', (tester) async {
    final input = sampleBackup();
    (input['gifts'] as List).first['relatedRecordId'] = 99;
    final plan = const BackupPlanner()
        .preview(utf8.encode(jsonEncode(input)), emptyBackup());
    final service = PreviewService(plan);
    await tester.pumpWidget(MaterialApp(
        home:
            BackupRestoreScreen(service: service, initialBytes: Uint8List(0))));
    await tester.pumpAndSettle();
    final apply = find.byKey(const ValueKey('backup-apply'));
    await tester.scrollUntilVisible(apply, 350);
    final button = tester.widget<FilledButton>(apply);
    expect(button.onPressed, isNull);
    expect(service.writes, 0);
  });

  testWidgets('恢复预览说明备份格式与旧身份补齐行为', (tester) async {
    final plan = const BackupPlanner().preview(
        utf8.encode(jsonEncode(sampleBackup(legacy: true))), emptyBackup());
    await tester.pumpWidget(MaterialApp(
      home: BackupRestoreScreen(
        service: PreviewService(plan),
        initialBytes: Uint8List(0),
      ),
    ));
    await tester.pumpAndSettle();

    expect(plan.sourceFormatVersion, '2.0');
    expect(plan.legacyIdentityCount, 4);
    expect(find.textContaining('已识别 JSON 备份格式 2.0'), findsOneWidget);
    expect(find.textContaining('恢复时会自动补齐'), findsOneWidget);
    expect(find.textContaining('原备份文件保持不变'), findsOneWidget);
  });
}
