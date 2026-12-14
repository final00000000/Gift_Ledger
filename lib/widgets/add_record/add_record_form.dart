import '../app_selection.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/gift.dart';
import '../../models/guest.dart';
import '../../theme/app_theme.dart';
import '../custom_numpad.dart';
import 'record_note_field.dart';
import 'payment_method_field.dart';
import '../privacy_aware_text.dart';

part 'add_record_form_fields.dart';

/// 记录表单的展示层；输入值和草稿始终由页面状态持有。
class AddRecordForm extends StatelessWidget {
  const AddRecordForm({
    super.key,
    required this.amount,
    this.paymentMethod = 'unknown',
    this.selectedContactLabel,
    this.onPaymentChanged,
    this.linkField,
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
  final Widget? linkField;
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
    final accentColor = isReceived
        ? AppTheme.colors(context).primary
        : AppTheme.colors(context).accent;
    final isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;
    final topContentInset =
        MediaQuery.paddingOf(context).top + kToolbarHeight + AppTheme.spacingS;

    return Scaffold(
      backgroundColor: AppTheme.colors(context).background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('新增礼金',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppTheme.colors(context).textPrimary,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              accentColor.withValues(alpha: 0.08),
              AppTheme.colors(context).background,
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
                  padding: EdgeInsets.fromLTRB(AppTheme.spacingL,
                      topContentInset, AppTheme.spacingL, AppTheme.spacingL),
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
                      _buildNeoSection(context, '记录类型',
                          _buildPremiumTypeSelector(context, accentColor)),
                      const SizedBox(height: 24),
                      _buildNeoSection(
                          context, '基本信息', _buildInfoSection(context)),
                      if (linkField != null) ...[
                        const SizedBox(height: 20),
                        linkField!,
                      ],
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
        color: AppTheme.colors(context).surface,
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.05),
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
              color: AppTheme.colors(context).textSecondary,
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
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.12),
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
              color: AppTheme.colors(context).textSecondary,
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
                    color: accentColor.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  amount,
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.colors(context).textPrimary,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // 分割线
          Divider(color: AppTheme.colors(context).border, height: 1),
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
                                color: accentColor.withValues(alpha: 0.4),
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
                            ? (ThemeData.estimateBrightnessForColor(
                                        accentColor) ==
                                    Brightness.dark
                                ? Colors.white
                                : Colors.black87)
                            : accentColor.withValues(alpha: 0.8),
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

  Widget _buildPremiumTypeSelector(BuildContext context, Color accentColor) {
    return Container(
      height: 60,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildTypeButton(context, '收礼', true, accentColor),
          _buildTypeButton(
              context, '送礼', false, AppTheme.colors(context).accent),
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
                      color: color.withValues(alpha: 0.3),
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
                        ? Theme.of(context).colorScheme.onPrimary
                        : Theme.of(context).colorScheme.onSecondary)
                    : AppTheme.colors(context).textSecondary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
