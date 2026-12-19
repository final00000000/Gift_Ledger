import 'dart:typed_data';

import 'ledger/ledger_design.dart';
import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:gift_ledger/widgets/app_selection.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/excel_export.dart';
import '../services/export_service.dart';
import '../screens/backup_restore_screen.dart';
import '../services/security_service.dart';
import '../utils/security_unlock.dart';
import 'excel_export_dialog.dart';

class ExportDialogs {
  static final ExportService _exportService = ExportService();

  static Future<void> showExportOptions(BuildContext context) async {
    final parentContext = context;
    final exportService = _exportService;
    final choice = await showAppChoiceSheet<String>(
      context: context,
      title: '导出数据',
      subtitle: '支持备份还原或导出表格查看',
      choices: const [
        AppChoice(
          value: 'json',
          icon: Icons.data_object_rounded,
          label: Text('导出为 JSON (备份)'),
          subtitle: Text('含凭证；图片总量最多 20 MB，文件最多 32 MB'),
        ),
        AppChoice(
          value: 'excel',
          icon: Icons.table_chart_rounded,
          label: Text('导出为 Excel'),
          subtitle: Text('生成表格文件，便于在电脑查看编辑'),
        ),
        AppChoice(
          value: 'snapshot',
          icon: Icons.history_rounded,
          label: Text('保存恢复前快照'),
          subtitle: Text('导出最近一次恢复前的账本快照'),
        ),
      ],
    );
    if (choice == null || !parentContext.mounted) return;
    switch (choice) {
      case 'json':
        await _performExport(
            parentContext, 'JSON', () => exportService.exportToJson());
      case 'excel':
        await _configureExcelExport(parentContext, exportService);
      case 'snapshot':
        await _performExport(
            parentContext, '快照', () => exportService.exportRecoverySnapshot());
    }
  }

  static Future<void> _configureExcelExport(
      BuildContext context, ExportService exportService) async {
    final security = SecurityService();
    final isUnlocked = await security.ensureUnlocked(context);
    if (!isUnlocked || !context.mounted) return;

    ExcelExportSnapshot? snapshot;
    Object? optionsError;
    _showLoading(context, '正在读取导出范围...');
    try {
      snapshot = await exportService.loadExcelExportSnapshot();
    } catch (error) {
      optionsError = error;
    } finally {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
    if (!context.mounted || !security.isUnlocked.value) return;
    if (optionsError != null) {
      _showError(context, '读取导出范围失败: $optionsError');
      return;
    }
    if (snapshot == null) return;

    final filter =
        await ExcelExportDialog.show(context, options: snapshot.options);
    if (!context.mounted || filter == null || !security.isUnlocked.value) {
      return;
    }

    Uint8List? bytes;
    Object? buildError;
    _showLoading(context, '正在生成 Excel 表格...');
    try {
      bytes = await exportService.buildExcelBytes(
        snapshot: snapshot,
        filter: filter,
      );
    } catch (error) {
      buildError = error;
    } finally {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
    if (!context.mounted || !security.isUnlocked.value) return;
    if (buildError is EmptyExcelExportException) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('所选范围没有可导出的记录，请调整筛选条件。')),
      );
      return;
    }
    if (buildError != null) {
      _showError(context, '导出失败: $buildError');
      return;
    }
    if (bytes == null) return;

    await _performExport(
      context,
      'Excel',
      () => exportService.saveExcelBytes(bytes!),
    );
  }

  static Future<void> showImportOptions(
      BuildContext context, VoidCallback? onSuccess) async {
    final scaffoldContext = context;
    final choice = await showAppChoiceSheet<String>(
      context: context,
      title: '导入数据',
      subtitle: 'JSON 恢复会先校验并保存恢复前快照；Excel 仅导入表格明细',
      choices: const [
        AppChoice(
          value: 'json',
          icon: Icons.data_object_rounded,
          label: Text('从 JSON 恢复'),
          subtitle: Text('恢复之前的备份文件'),
        ),
        AppChoice(
          value: 'excel',
          icon: Icons.table_chart_rounded,
          label: Text('从 Excel 导入'),
          subtitle: Text('导入编辑好的表格数据'),
        ),
      ],
    );
    if (choice == null || !scaffoldContext.mounted) return;
    if (choice == 'json') {
      if (!await SecurityService().ensureUnlocked(scaffoldContext)) {
        return;
      }
      if (!scaffoldContext.mounted) return;
      final restored = await Navigator.of(scaffoldContext).push<bool>(
        MaterialPageRoute(builder: (_) => const BackupRestoreScreen()),
      );
      if (restored == true) onSuccess?.call();
      return;
    }
    _showExcelTips(scaffoldContext, onSuccess);
  }

  static void _showExcelTips(
      BuildContext parentContext, VoidCallback? onSuccess) {
    showDialog(
      context: parentContext,
      builder: (dialogContext) => AppDialog(
        title: const Text('Excel 导入说明'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('请确保 Excel 文件符合以下格式：'),
            SizedBox(height: 8),
            Text('1. 第一行必须是表头'),
            Text('2. 必需列：姓名, 金额, 类型'),
            Text('3. 类型列填写：收礼 或 送礼'),
            Text('4. 其他列：关系, 事由, 日期, 备注'),
            SizedBox(height: 12),
            Text('提示：同名联系人不唯一时跳过该行，请先核对身份；其余按姓名匹配或新建。'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              // 使用父级context而不是对话框context
              await _pickAndImport(parentContext, ['xlsx', 'xls'], onSuccess,
                  isJson: false);
            },
            child: const Text('选择文件'),
          ),
        ],
      ),
    );
  }

  static Future<void> _performExport(BuildContext context, String type,
      Future<String?> Function() exportFunc) async {
    if (!await SecurityService().ensureUnlocked(context)) return;
    if (!context.mounted) return;
    String? path;
    Object? exportError;

    _showLoading(context, '正在导出 $type...');

    try {
      path = await exportFunc();
    } catch (e) {
      exportError = e;
    }

    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    if (!context.mounted) return;

    if (exportError != null) {
      _showError(context, '导出失败: $exportError');
      return;
    }

    if (path != null) {
      final message =
          path.startsWith('/') || path.startsWith('\\') || path.contains(':')
              ? '文件已保存: $path'
              : path;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
    // path == null 表示用户取消，不做任何提示
  }

  static Future<void> _pickAndImport(
      BuildContext context, List<String> extensions, VoidCallback? onSuccess,
      {required bool isJson}) async {
    if (!await SecurityService().ensureUnlocked(context)) return;
    if (!context.mounted) return;
    final dialogContext = context;
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
      );
    } catch (e) {
      if (dialogContext.mounted) {
        _showError(dialogContext, '选择文件失败: $e');
      }
      return;
    }

    if (result == null || result.files.single.path == null) {
      // 用户取消了选择
      return;
    }

    if (!dialogContext.mounted) return;
    String path = result.files.single.path!;

    _showLoading(dialogContext, '正在导入数据...');

    bool loadingDismissed = false;
    void dismissLoading() {
      if (!loadingDismissed && navigator.context.mounted) {
        loadingDismissed = true;
        navigator.pop();
      }
    }

    try {
      ImportResult importResult;
      if (isJson) {
        importResult = await _exportService.importFromJson(path);
      } else {
        importResult = await _exportService.importFromExcel(path);
      }

      dismissLoading();

      if (messenger.mounted) {
        _showImportResult(messenger.context, importResult, onSuccess);
      }
    } catch (e) {
      dismissLoading();
      if (dialogContext.mounted) {
        // 显示详细的错误信息
        String errorMsg = e.toString();
        if (errorMsg.contains('Excel')) {
          errorMsg =
              'Excel文件格式错误，请检查：\n1. 是否为有效的xlsx/xls文件\n2. 第一行是否包含表头\n3. 是否包含姓名、金额、类型列';
        } else if (errorMsg.contains('JSON') || errorMsg.contains('json')) {
          errorMsg = 'JSON文件格式错误，请确保文件是由本应用导出的备份文件';
        }

        showDialog(
          context: dialogContext,
          builder: (context) => AppDialog(
            title: const Text('导入失败'),
            content: Text(errorMsg),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('确定'),
              ),
            ],
          ),
        );
      }
    }
  }

  static void _showImportResult(
      BuildContext context, ImportResult result, VoidCallback? onSuccess) {
    showDialog(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('导入完成'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('成功导入宾客: ${result.insertedGuests} 位'),
            Text('成功导入礼金: ${result.insertedGifts} 条'),
            if (result.errors.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('警告: ${result.errors.length} 条数据导入失败'),
              const SizedBox(height: 4),
              Container(
                height: 100,
                width: double.maxFinite,
                decoration: BoxDecoration(
                  color: LedgerColors.of(context).inset,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    result.errors.join('\n'),
                    style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.error),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              onSuccess?.call();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  static void _showLoading(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Text(message),
            ],
          ),
        ),
      ),
    );
  }

  static void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message,
            style: TextStyle(color: Theme.of(context).colorScheme.onError)),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }
}
