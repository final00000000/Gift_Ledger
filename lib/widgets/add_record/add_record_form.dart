import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../theme/app_theme.dart';
import '../custom_numpad.dart';
import 'record_note_field.dart';
import 'payment_method_field.dart';
import '../privacy_aware_text.dart';

/// 记录表单的展示层；输入值和草稿始终由页面状态持有。
class AddRecordForm extends StatelessWidget {
  const AddRecordForm({
    super.key,
    required this.amount,
    this.paymentMethod = 'unknown',
    this.selectedContactLabel,
    this.onPaymentChanged,
    required this.isReceived,
    required this.eventType,
    required this.relationship,
    required this.selectedDate,
    required this.isSaving,
    required this.showNumpad,
    required this.nameController,
    required this.noteController,
    required this.nameFocusNode,
    required this.nameLayerLink,
    required this.onAmountChanged,
    required this.onReceivedChanged,
    required this.onEventTypeChanged,
    required this.onRelationshipChanged,
    required this.onNumpadVisibilityChanged,
    required this.onSelectDate,
    required this.onSave,
    required this.onDigitPressed,
    required this.onDelete,
  });

  final String amount;
  final String paymentMethod;
  final String? selectedContactLabel;
  final ValueChanged<String>? onPaymentChanged;
  final bool isReceived;
  final String eventType;
  final String relationship;
  final DateTime selectedDate;
  final bool isSaving;
  final bool showNumpad;
  final TextEditingController nameController;
  final TextEditingController noteController;
  final FocusNode nameFocusNode;
  final LayerLink nameLayerLink;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<bool> onReceivedChanged;
  final ValueChanged<String> onEventTypeChanged;
  final ValueChanged<String> onRelationshipChanged;
  final ValueChanged<bool> onNumpadVisibilityChanged;
  final VoidCallback onSelectDate;
  final VoidCallback onSave;
  final ValueChanged<String> onDigitPressed;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final accentColor =
        isReceived ? context.ledgerColors.red : context.ledgerColors.gold;
    final isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: context.ledgerColors.inset,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('新增礼金',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: context.ledgerColors.ink,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(accentColor.withValues(alpha: 0.08),
                  context.ledgerColors.paper),
              context.ledgerColors.paper,
            ],
          ),
        ),
        child: GestureDetector(
          onTap: () {
            // 点击空白处收起所有键?
            FocusScope.of(context).unfocus();
            onNumpadVisibilityChanged(false);
          },
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(AppTheme.spacingL, 100,
                      AppTheme.spacingL, AppTheme.spacingL),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
                          // 点击金额卡片内容区域（非快捷按钮），先清空金额再显示数字键盘
                          FocusScope.of(context).unfocus();
                          onAmountChanged('0');
                          onNumpadVisibilityChanged(true);
                        },
                        child: _buildAmountCard(context, accentColor),
                      ),
                      const SizedBox(height: 24),
                      _buildNeoSection(
                          context, '记录类型', _buildPremiumTypeSelector(context)),
                      const SizedBox(height: 24),
                      _buildNeoSection(
                          context, '基本信息', _buildInfoSection(context)),
                      const SizedBox(height: 24),
                      _buildNeoSection(
                          context, '高级选项', _buildAdvancedSection(context)),
                      const SizedBox(height: 24),
                      // 给底部按钮留出空间，键盘显示时不需?
                      if (!isKeyboardVisible) const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
              // 键盘显示时隐藏保存按?
              if (!isKeyboardVisible) _buildStickySaveBar(context, accentColor),

              // 当请求显示且系统键盘未弹出时，显示自定义数字键盘
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOutCubic,
                alignment: Alignment.topCenter,
                child: (showNumpad && !isKeyboardVisible)
                    ? _buildCustomNumPad(context)
                    : const SizedBox(width: double.infinity, height: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStickySaveBar(BuildContext context, Color accentColor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: _buildPremiumSaveButton(context, accentColor),
    );
  }

  Widget _buildNeoSection(BuildContext context, String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: context.ledgerColors.muted,
              letterSpacing: 1.5,
            ),
          ),
        ),
        child,
      ],
    );
  }

  Widget _buildAmountCard(BuildContext context, Color accentColor) {
    final quickAmounts = [100, 200, 500, 1000, 2000, 5000, 10000];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Text(
            '礼金金额',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: context.ledgerColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '¥',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amount,
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    color: context.ledgerColors.ink,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 分割线
          Divider(color: context.ledgerColors.line, height: 1),
          const SizedBox(height: 16),
          // 内部快捷选择器
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: quickAmounts.map((quickAmount) {
                final amountStr = quickAmount.toString();
                final isSelected = amount == amountStr;
                return GestureDetector(
                  onTap: () {
                    // 阻止冒泡到父GestureDetector (如果有的话，但这里我们已经在内部了)
                    onAmountChanged(amountStr);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.only(right: 12),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? accentColor
                          : accentColor.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Text(
                      '¥$quickAmount',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? (isReceived
                                ? context.ledgerColors.onRed
                                : Theme.of(context).colorScheme.onSecondary)
                            : accentColor,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildPremiumTypeSelector(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildTypeButton(context, '收礼', true, context.ledgerColors.red),
          _buildTypeButton(context, '送礼', false, context.ledgerColors.gold),
        ],
      ),
    );
  }

  Widget _buildTypeButton(
      BuildContext context, String label, bool value, Color color) {
    final isSelected = isReceived == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onReceivedChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: isSelected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    )
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isSelected
                    ? (value
                        ? context.ledgerColors.onRed
                        : Theme.of(context).colorScheme.onSecondary)
                    : context.ledgerColors.muted,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoSection(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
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
                        fontSize: 12, color: context.ledgerColors.gold))),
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
          foregroundColor: isReceived
              ? context.ledgerColors.onRed
              : Theme.of(context).colorScheme.onSecondary,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: isSaving
            ? CircularProgressIndicator(color: context.ledgerColors.muted)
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
        color: context.ledgerColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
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
            color: context.ledgerColors.muted, fontWeight: FontWeight.w500),
        prefixIcon: Icon(icon, color: context.ledgerColors.red),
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
          color: context.ledgerColors.inset,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: context.ledgerColors.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontSize: 10,
                          color: context.ledgerColors.muted,
                          fontWeight: FontWeight.w800)),
                  Text(value,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: context.ledgerColors.ink)),
                ],
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: 20, color: context.ledgerColors.muted),
          ],
        ),
      ),
    );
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

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: context.ledgerColors.line,
                      borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 24),
              Text(title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: items.map((item) {
                  final isSelected = item == current;
                  return GestureDetector(
                    onTap: () {
                      onSelect(item);
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? context.ledgerColors.red
                            : context.ledgerColors.inset,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4))
                              ]
                            : null,
                      ),
                      child: Text(
                        item,
                        style: TextStyle(
                          color: isSelected
                              ? Theme.of(context).colorScheme.onPrimary
                              : context.ledgerColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );

    // 弹窗关闭后，再次确保取消焦点，防止键盘弹出
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Widget _buildCustomNumPad(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.ledgerColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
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
