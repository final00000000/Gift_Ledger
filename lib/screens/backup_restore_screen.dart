import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../services/backup/backup_plan.dart';
import '../services/backup/backup_service.dart';
import '../services/backup/backup_validation.dart';
import '../services/security_service.dart';
import '../widgets/backup/backup_restore_view.dart';
import '../widgets/privacy/privacy_guard.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key, this.service, this.initialBytes});
  final BackupService? service;
  final Uint8List? initialBytes;

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  late final BackupService _service = widget.service ?? BackupService();
  BackupPlan? _plan;
  Uint8List? _bytes;
  String? _error;
  String? _phase;
  bool _acknowledged = false;
  bool _complete = false;
  bool _committing = false;
  int _repairedAttachments = 0;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.initialBytes != null) _preview(widget.initialBytes!);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
          type: FileType.custom, allowedExtensions: ['json'], withData: kIsWeb);
      if (!mounted || result == null) return;
      final file = result.files.single;
      if (file.size > maxBackupBytes) {
        setState(() => _error = '文件超过 32 MB，请选择较小的备份');
        return;
      }
      final bytes = file.bytes ??
          (file.path == null ? null : await _service.readPath(file.path!));
      if (bytes != null && mounted) await _preview(bytes);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    }
  }

  Future<void> _preview(Uint8List bytes) async {
    setState(() {
      _phase = '正在检查格式、关联与凭证';
      _error = null;
      _plan = null;
      _bytes = bytes;
      _acknowledged = false;
    });
    try {
      final plan = await _service.preview(bytes);
      if (mounted) setState(() => _plan = plan);
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _phase = null);
    }
  }

  Future<void> _apply() async {
    if (_phase != null ||
        _plan == null ||
        !SecurityService().isUnlocked.value) {
      return;
    }
    setState(() {
      _phase = '正在保存恢复前快照并写入';
      _error = null;
      _committing = true;
    });
    try {
      final result =
          await _service.apply(_plan!, acknowledgeSameNames: _acknowledged);
      if (mounted) {
        setState(() {
          _complete = true;
          _repairedAttachments = result.repairedAttachments;
        });
      }
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollController.hasClients) {
            _scrollController.jumpTo(0);
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) {
        setState(() {
          _phase = null;
          _committing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_committing,
        child: PrivacyGuard(
          child: BackupRestoreView(
            plan: _plan,
            phase: _phase,
            error: _error,
            complete: _complete,
            acknowledged: _acknowledged,
            repairedAttachments: _repairedAttachments,
            byteCount: _bytes?.length,
            scrollController: _scrollController,
            onPick: _pick,
            onApply: _apply,
            onFinish: () => Navigator.pop(context, true),
            onAcknowledged: (value) => setState(() => _acknowledged = value),
            onPreview: _bytes == null ? null : () => _preview(_bytes!),
          ),
        ),
      );
}

String _message(Object error) => error
    .toString()
    .replaceFirst(RegExp(r'^(FormatException|Bad state|Exception):\s*'), '');
