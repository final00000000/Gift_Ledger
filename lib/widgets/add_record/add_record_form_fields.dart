part of 'add_record_form.dart';

/// 表单字段与选择面板共用当前页面主题。
extension _AddRecordFormFields on AddRecordForm {
  Widget _buildInfoSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildNeoInput(
            context,
            controller: nameController,
            focusNode: nameFocusNode,
            hint: '联系人姓名',
            icon: Icons.person_rounded,
            layerLink: nameLayerLink,
          ),
          if (selectedContactLabel != null) ...[
            const SizedBox(height: 8),
            Align(
                alignment: Alignment.centerLeft,
                child: PrivacyAwareText(selectedContactLabel!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.colors(context).accent))),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1),
          ),
          Row(
            children: [
              Expanded(
                child: _buildChoiceChip(
                  context,
                  label: '事由',
                  value: eventType,
                  icon: Icons.celebration_rounded,
                  onTap: () => _showPicker(
                    context,
                    title: '选择事由',
                    items: EventTypes.all,
                    current: eventType,
                    onSelect: onEventTypeChanged,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildChoiceChip(
                  context,
                  label: '关系',
                  value: relationship,
                  icon: Icons.people_alt_rounded,
                  onTap: () => _showPicker(
                    context,
                    title: '选择关系',
                    items: RelationshipTypes.all,
                    current: relationship,
                    onSelect: onRelationshipChanged,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumSaveButton(BuildContext context, Color accentColor) {
    return SizedBox(
      width: double.infinity,
      height: 64,
      child: ElevatedButton(
        onPressed: isSaving ? null : onSave,
        style: ElevatedButton.styleFrom(
          backgroundColor: accentColor,
          foregroundColor: ThemeData.estimateBrightnessForColor(accentColor) ==
                  Brightness.dark
              ? Colors.white
              : Colors.black87,
          elevation: 8,
          shadowColor: accentColor.withValues(alpha: 0.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: isSaving
            ? CircularProgressIndicator(
                color: ThemeData.estimateBrightnessForColor(accentColor) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black87)
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded),
                  SizedBox(width: 12),
                  Text('保存记录',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2)),
                ],
              ),
      ),
    );
  }

  Widget _buildAdvancedSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildChoiceChip(
            context,
            label: '日期',
            value: DateFormat('yyyy年MM月dd日', 'zh_CN').format(selectedDate),
            icon: Icons.calendar_month_rounded,
            onTap: onSelectDate,
            fullWidth: true,
          ),
          const SizedBox(height: 16),
          if (onPaymentChanged != null) ...[
            PaymentMethodField(
                value: paymentMethod, onChanged: onPaymentChanged!),
            const SizedBox(height: 16),
          ],
          RecordNoteField(
            controller: noteController,
            onTap: () {
              FocusScope.of(context).unfocus();
              onNumpadVisibilityChanged(false);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNeoInput(
    BuildContext context, {
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    LayerLink? layerLink,
    FocusNode? focusNode,
  }) {
    // 基础输入?
    Widget textField = TextField(
      controller: controller,
      focusNode: focusNode,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      onTap: () {
        FocusScope.of(context).unfocus(); // 收起键盘
        // 点击输入框时隐藏自定义数字键?
        onNumpadVisibilityChanged(false);
      },
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
            color: AppTheme.colors(context).textSecondary,
            fontWeight: FontWeight.w500),
        prefixIcon: Icon(icon, color: AppTheme.colors(context).primary),
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );

    // 如果提供?layerLink，则包裹 CompositedTransformTarget
    if (layerLink != null) {
      return CompositedTransformTarget(
        link: layerLink,
        child: textField,
      );
    }

    return textField;
  }

  Widget _buildChoiceChip(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    bool fullWidth = false,
  }) {
    return GestureDetector(
      onTap: () {
        // 使用 FocusManager 直接清除主焦点，比 FocusScope 更可靠
        FocusManager.instance.primaryFocus?.unfocus();
        onTap();
      },
      child: Container(
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.colors(context).background,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppTheme.colors(context).textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.colors(context).textSecondary,
                          fontWeight: FontWeight.w800)),
                  Text(value,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.colors(context).textPrimary)),
                ],
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: AppTheme.colors(context).textSecondary),
          ],
        ),
      ),
    );
  }

  IconData _pickerItemIcon(String title, String item) {
    if (title.contains('关系')) {
      return switch (item) {
        '亲戚' => Icons.family_restroom_rounded,
        '朋友' => Icons.people_outline_rounded,
        '同事' => Icons.work_outline_rounded,
        '同学' => Icons.school_outlined,
        '邻居' => Icons.home_outlined,
        _ => Icons.person_outline_rounded,
      };
    }
    return switch (item) {
      '婚礼' => Icons.favorite_outline_rounded,
      '满月' => Icons.child_care_rounded,
      '乔迁' => Icons.home_outlined,
      '生日' => Icons.cake_outlined,
      '升学' => Icons.school_outlined,
      '过年' => Icons.celebration_outlined,
      '白事' => Icons.local_florist_outlined,
      _ => Icons.card_giftcard_rounded,
    };
  }

  void _showPicker(
    BuildContext context, {
    required String title,
    required List<String> items,
    required String current,
    required Function(String) onSelect,
  }) async {
    // 显示前清除焦点 - 使用 FocusManager 直接操作
    FocusManager.instance.primaryFocus?.unfocus();

    final selected = await showAppChoiceSheet<String>(
      context: context,
      title: title,
      subtitle: title.contains('关系') ? '选择与对方的关系' : '选择最贴近这笔人情的分类',
      selected: current,
      choices: [
        for (final item in items)
          AppChoice(
            value: item,
            label: Text(item),
            icon: _pickerItemIcon(title, item),
          ),
      ],
    );
    if (selected != null && context.mounted) onSelect(selected);

    // 弹窗关闭后，再次确保取消焦点，防止键盘弹出
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Widget _buildCustomNumPad(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: CustomNumpad(
        onDigitPressed: onDigitPressed,
        onDelete: onDelete,
        onDone: onSave,
      ),
    );
  }
}
