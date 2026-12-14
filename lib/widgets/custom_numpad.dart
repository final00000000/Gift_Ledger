import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class CustomNumpad extends StatelessWidget {
  final Function(String) onDigitPressed;
  final VoidCallback onDelete;
  final VoidCallback? onDone;

  const CustomNumpad({
    super.key,
    required this.onDigitPressed,
    required this.onDelete,
    this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.colors(context).surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusLarge),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.colors(context).shadow.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildRow(context, ['1', '2', '3']),
          const SizedBox(height: AppTheme.spacingS),
          _buildRow(context, ['4', '5', '6']),
          const SizedBox(height: AppTheme.spacingS),
          _buildRow(context, ['7', '8', '9']),
          const SizedBox(height: AppTheme.spacingS),
          _buildBottomRow(context),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children:
          digits.map((digit) => _buildDigitButton(context, digit)).toList(),
    );
  }

  Widget _buildBottomRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildDigitButton(context, '.'),
        _buildDigitButton(context, '0'),
        _buildActionButton(
          context,
          icon: Icons.backspace_outlined,
          onPressed: onDelete,
          color: AppTheme.colors(context).textSecondary,
        ),
      ],
    );
  }

  Widget _buildDigitButton(BuildContext context, String digit) {
    return SizedBox(
      width: 80,
      height: 56,
      child: Material(
        color: AppTheme.colors(context).background,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        child: InkWell(
          onTap: () => onDigitPressed(digit),
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          child: Center(
            child: Text(
              digit,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w500,
                color: AppTheme.colors(context).textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return SizedBox(
      width: 80,
      height: 56,
      child: Material(
        color: AppTheme.colors(context).background,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
          child: Center(
            child: Icon(icon, color: color, size: 28),
          ),
        ),
      ),
    );
  }
}
