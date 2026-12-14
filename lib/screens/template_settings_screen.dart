import 'package:gift_ledger/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/template_service.dart';
import '../widgets/custom_toast.dart';

/// 话术模板编辑页面
class TemplateSettingsScreen extends StatefulWidget {
  const TemplateSettingsScreen({super.key});

  @override
  State<TemplateSettingsScreen> createState() => _TemplateSettingsScreenState();
}

class _TemplateSettingsScreenState extends State<TemplateSettingsScreen> {
  final TemplateService _templateService = TemplateService();
  List<String> _templates = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    final templates = await _templateService.getTemplates();
    if (mounted) {
      setState(() {
        _templates = templates;
        _isLoading = false;
      });
    }
  }

  Future<void> _addTemplate() async {
    final result = await _showEditDialog();
    if (result != null && result.isNotEmpty) {
      final success = await _templateService.addTemplate(result);
      if (success) {
        await _loadTemplates();
        if (mounted) {
          CustomToast.show(context, '模板添加成功');
        }
      } else {
        if (mounted) {
          CustomToast.show(
              context, '最多可保存 ${TemplateService.maxTemplates} 个模板');
        }
      }
    }
  }

  Future<void> _editTemplate(int index) async {
    final result = await _showEditDialog(initialValue: _templates[index]);
    if (result != null && result.isNotEmpty) {
      await _templateService.updateTemplate(index, result);
      await _loadTemplates();
      if (mounted) {
        CustomToast.show(context, '模板已更新');
      }
    }
  }

  Future<void> _deleteTemplate(int index) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('删除模板'),
        content: const Text('确定要删除这个模板吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
                foregroundColor: AppTheme.colors(context).error),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _templateService.deleteTemplate(index);
      await _loadTemplates();
      if (mounted) {
        CustomToast.show(context, '模板已删除');
      }
    }
  }

  Future<void> _resetToDefault() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('恢复默认'),
        content: const Text('确定要恢复默认模板吗？当前自定义模板将被清除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
                foregroundColor: AppTheme.colors(context).error),
            child: const Text('恢复'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _templateService.resetToDefault();
      await _loadTemplates();
      if (mounted) {
        CustomToast.show(context, '已恢复默认模板');
      }
    }
  }

  Future<String?> _showEditDialog({String? initialValue}) async {
    final controller = TextEditingController(text: initialValue);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AppDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(initialValue == null ? '添加模板' : '编辑模板'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: '输入话术模板...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.colors(context).primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '可用占位符：',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.colors(context).textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildPlaceholderRow(context, '{对方}', '对方姓名'),
                  _buildPlaceholderRow(context, '{事件}', '事件类型'),
                  _buildPlaceholderRow(context, '{金额}', '礼金金额'),
                  _buildPlaceholderRow(context, '{我的事件}', '您的事件'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    return result;
  }

  Widget _buildPlaceholderRow(
      BuildContext context, String placeholder, String description) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.colors(context).primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              placeholder,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.colors(context).primary,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            description,
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.colors(context).textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          '话术模板',
          style: TextStyle(
            color: AppTheme.colors(context).textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 20,
          ),
        ),
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.colors(context).textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_templates.isNotEmpty)
            IconButton(
              icon: Icon(Icons.restore_rounded,
                  color: AppTheme.colors(context).textSecondary),
              onPressed: _resetToDefault,
              tooltip: '恢复默认',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: _templates.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          padding: const EdgeInsets.all(AppTheme.spacingL),
                          itemCount: _templates.length,
                          itemBuilder: (context, index) =>
                              _buildTemplateCard(index),
                        ),
                ),
                _buildAddButton(),
              ],
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 64,
            color:
                AppTheme.colors(context).textSecondary.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            '暂无模板',
            style: TextStyle(
              fontSize: 16,
              color: AppTheme.colors(context).textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击下方按钮添加话术模板',
            style: TextStyle(
              fontSize: 14,
              color:
                  AppTheme.colors(context).textSecondary.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard(int index) {
    final template = _templates[index];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.colors(context).border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color:
                      AppTheme.colors(context).primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  TemplateService.styleFor(template, index: index),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.colors(context).primary,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.edit_rounded, size: 20),
                color: AppTheme.colors(context).textSecondary,
                onPressed: () => _editTemplate(index),
                tooltip: '编辑',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppTheme.colors(context).error,
                onPressed: () => _deleteTemplate(index),
                tooltip: '删除',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            template,
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.colors(context).textPrimary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    final canAdd = _templates.length < TemplateService.maxTemplates;

    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingL),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            if (!canAdd)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '最多可保存 ${TemplateService.maxTemplates} 个模板',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.colors(context)
                        .textSecondary
                        .withValues(alpha: 0.6),
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canAdd ? _addTemplate : null,
                icon: const Icon(Icons.add_rounded),
                label: const Text('添加模板'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.colors(context).primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  disabledBackgroundColor: AppTheme.colors(context)
                      .textSecondary
                      .withValues(alpha: 0.2),
                  disabledForegroundColor:
                      AppTheme.colors(context).textSecondary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
