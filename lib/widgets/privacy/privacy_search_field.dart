import 'package:flutter/material.dart';

import '../../services/security_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/security_unlock.dart';

/// 隐藏搜索词时保留页面持有的控制器和筛选结果，不重新加载数据。
class PrivacySearchField extends StatelessWidget {
  const PrivacySearchField({
    super.key,
    required this.controller,
    required this.hasQuery,
  });

  final TextEditingController controller;
  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: SecurityService().isUnlocked,
      builder: (context, isUnlocked, _) {
        if (!isUnlocked) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Icon(Icons.visibility_off_outlined,
                    color: AppTheme.colors(context).textSecondary),
                const SizedBox(width: 12),
                const Expanded(child: Text('搜索条件已隐藏')),
                TextButton(
                  onPressed: () async {
                    await SecurityService().ensureUnlocked(context);
                  },
                  child: const Text('恢复显示'),
                ),
              ],
            ),
          );
        }
        return TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: '搜索姓名',
            prefixIcon: Icon(Icons.search,
                color: AppTheme.colors(context).textSecondary),
            suffixIcon: hasQuery
                ? IconButton(
                    icon: Icon(Icons.clear,
                        color: AppTheme.colors(context).textSecondary),
                    onPressed: controller.clear,
                  )
                : null,
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        );
      },
    );
  }
}
