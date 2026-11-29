import 'package:flutter/material.dart';

import '../../services/security_service.dart';
import '../../utils/security_unlock.dart';

/// 编辑过程中重新锁定时遮住表单，保留控制器和草稿状态。
class PrivacyGuard extends StatefulWidget {
  const PrivacyGuard({super.key, required this.child, this.onLocked});

  final Widget child;
  final VoidCallback? onLocked;

  @override
  State<PrivacyGuard> createState() => _PrivacyGuardState();
}

class _PrivacyGuardState extends State<PrivacyGuard> {
  final _security = SecurityService();

  @override
  void initState() {
    super.initState();
    _security.isUnlocked.addListener(_onPrivacyChanged);
  }

  void _onPrivacyChanged() {
    if (!_security.isUnlocked.value) {
      // OverlayEntry 不属于表单子树，交由页面立即撤下联系人建议。
      widget.onLocked?.call();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _security.isUnlocked.removeListener(_onPrivacyChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = _security.isUnlocked.value;
    return Stack(
      alignment: Alignment.center,
      children: [
        Visibility(
          visible: unlocked,
          maintainState: true,
          child: widget.child,
        ),
        if (!unlocked)
          Material(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.visibility_off_outlined, size: 32),
                    const SizedBox(height: 12),
                    const Text('姓名和金额已隐藏，填写内容已保留'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => _security.ensureUnlocked(context),
                      child: const Text('验证后继续'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
