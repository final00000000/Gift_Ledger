import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_toast.dart';

part 'pin_code_dialog_view.dart';

class PinCodeDialog extends StatefulWidget {
  final bool isSettingPin; // 是否为设置模式
  final Future<void> Function(String)? onPinSet; // 设置成功回调（需要 await，确保落盘完成）
  final String? title;

  const PinCodeDialog({
    super.key,
    this.isSettingPin = false,
    this.onPinSet,
    this.title,
  });

  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const PinCodeDialog(),
    );
    return result ?? false;
  }

  @override
  State<PinCodeDialog> createState() => _PinCodeDialogState();
}

enum _DialogMode {
  enterPin, // 输入密码
  confirmPin, // 确认密码（设置模式）
  setHint, // 设置提示问题（设置模式）
  forgotPassword, // 忘记密码 - 输入答案
  resetPin, // 重置密码 - 输入新密码
  resetConfirm, // 重置密码 - 确认新密码
}

class _PinCodeDialogState extends State<PinCodeDialog>
    with SingleTickerProviderStateMixin {
  final SecurityService _securityService = SecurityService();
  String _pin = '';
  String? _firstPin; // 设置模式下，第一次输入的PIN
  _DialogMode _mode = _DialogMode.enterPin;

  // 提示问题相关
  final _questionController = TextEditingController();
  final _answerController = TextEditingController();
  String? _securityQuestion; // 忘记密码时显示的问题

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  // 锁定与次数相关状态
  int _remainingAttempts = 5;
  DateTime? _lockUntil;
  DateTime? _hintLockUntil;
  Timer? _countdownTimer;
  String _timerText = '';

  bool get _isLockedOutForPinEntry {
    // 锁定仅针对“验证旧密码”的入口，不应影响设置/重置新密码流程。
    return _lockUntil != null &&
        !widget.isSettingPin &&
        _mode == _DialogMode.enterPin;
  }

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0.0, end: 1.0)
        .chain(CurveTween(curve: Curves.elasticIn))
        .animate(_shakeController);

    if (widget.isSettingPin) {
      _mode = _DialogMode.enterPin;
    }
    _checkLockoutStatus();
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _countdownTimer?.cancel();
    _questionController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _checkLockoutStatus() async {
    final lockUntil = await _securityService.getLockUntil();
    final remaining = await _securityService.getRemainingAttempts();
    final hintLockUntil = await _securityService.getHintLockUntil();

    if (mounted) {
      setState(() {
        _lockUntil = lockUntil;
        _remainingAttempts = remaining;
        _hintLockUntil = hintLockUntil;
      });

      if (_lockUntil != null) {
        _startCountdown();
      }
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _updateTimerText();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_lockUntil == null || DateTime.now().isAfter(_lockUntil!)) {
        timer.cancel();
        setState(() {
          _lockUntil = null;
          _remainingAttempts = 5;
        });
      } else {
        _updateTimerText();
      }
    });
  }

  void _updateTimerText() {
    if (_lockUntil == null) return;
    final diff = _lockUntil!.difference(DateTime.now());
    final seconds = diff.inSeconds % 60;
    final minutes = diff.inMinutes;
    setState(() {
      _timerText =
          '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    });
  }

  void _onDigitPressed(String digit) {
    if (_isLockedOutForPinEntry) return; // 锁定中禁止输入（仅限验证旧密码）

    if (_pin.length < 6) {
      setState(() {
        _pin += digit;
      });
      HapticFeedback.lightImpact();

      if (_pin.length == 6) {
        _handlePinComplete();
      }
    }
  }

  void _onDelete() {
    if (_pin.isNotEmpty) {
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
      });
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _handlePinComplete() async {
    // 延迟一点，让用户看到第6个点亮起
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    switch (_mode) {
      case _DialogMode.enterPin:
        if (widget.isSettingPin) {
          // 设置模式：进入确认
          setState(() {
            _firstPin = _pin;
            _pin = '';
            _mode = _DialogMode.confirmPin;
          });
        } else {
          // 验证模式
          _handleVerifyLogic();
        }
        break;
      case _DialogMode.confirmPin:
        _handleConfirmLogic();
        break;
      case _DialogMode.resetPin:
        // 重置密码：进入确认
        setState(() {
          _firstPin = _pin;
          _pin = '';
          _mode = _DialogMode.resetConfirm;
        });
        break;
      case _DialogMode.resetConfirm:
        _handleResetConfirmLogic();
        break;
      default:
        break;
    }
  }

  Future<void> _handleVerifyLogic() async {
    // 先检查是否有密码设置
    final hasPin = await _securityService.hasPin();
    if (!hasPin) {
      // 没有密码，提示用户先设置密码
      if (mounted) {
        CustomToast.show(context, '请先设置安全密码', isError: true);
        Navigator.pop(context, false);
      }
      return;
    }

    final isValid = await _securityService.verifyPin(_pin);
    if (isValid) {
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context, true);
    } else {
      // 密码验证失败后，SecurityService 已经更新了失败次数
      // 现在获取最新的锁定状态和剩余次数
      await _checkLockoutStatus();

      if (mounted) {
        // 显示剩余次数提示（_checkLockoutStatus 已更新 _remainingAttempts 和 _lockUntil）
        if (_lockUntil != null) {
          CustomToast.show(context, '密码错误次数过多，请稍后重试', isError: true);
        } else {
          CustomToast.show(context, '密码错误，还剩 $_remainingAttempts 次机会',
              isError: true);
        }
        // _triggerError 会清空 _pin 和触发动画，无需重复 setState
        _triggerError();
      }
    }
  }

  void _handleConfirmLogic() {
    if (_pin == _firstPin) {
      // 两次一致，进入设置提示问题
      setState(() {
        _mode = _DialogMode.setHint;
      });
    } else {
      // 两次不一致
      CustomToast.show(context, '两次输入不一致，请重试', isError: true);
      setState(() {
        _pin = '';
        _firstPin = null;
        _mode = _DialogMode.enterPin;
      });
      _triggerError();
    }
  }

  Future<void> _handleResetConfirmLogic() async {
    if (_pin == _firstPin) {
      // 两次一致，保存新密码
      await _securityService.setPin(_pin);
      // 真正设置新密码后，才清除锁定状态与错误计数。
      await _securityService.clearLockout();
      // 重置成功后视为已通过验证，直接解锁，避免立刻又要求输入新密码。
      _securityService.unlock();
      HapticFeedback.mediumImpact();
      if (mounted) {
        CustomToast.show(context, '密码重置成功');
        Navigator.pop(context, true);
      }
    } else {
      // 两次不一致
      CustomToast.show(context, '两次输入不一致，请重试', isError: true);
      setState(() {
        _pin = '';
        _firstPin = null;
        _mode = _DialogMode.resetPin;
      });
      _triggerError();
    }
  }

  Future<void> _savePasswordWithHint() async {
    final question = _questionController.text.trim();
    final answer = _answerController.text.trim();

    // 验证问题和答案必填
    if (question.isEmpty) {
      CustomToast.show(context, '请输入提示问题', isError: true);
      return;
    }
    if (answer.isEmpty) {
      CustomToast.show(context, '请输入答案', isError: true);
      return;
    }

    // 保存密码（必须 await，避免对话框关闭后立刻验证却读不到刚写入的 PIN）
    try {
      if (widget.onPinSet != null) {
        await widget.onPinSet!(_firstPin!);
      } else {
        // 兜底：不传回调时默认写入到 SecurityService
        await _securityService.setPin(_firstPin!);
      }
    } catch (e) {
      if (mounted) {
        CustomToast.show(context, '保存密码失败，请重试', isError: true);
      }
      return;
    }

    // 保存提示问题和答案
    await _securityService.setSecurityHint(question, answer);

    HapticFeedback.mediumImpact();
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _showForgotPassword() async {
    // 检查是否设置了提示问题
    final hasHint = await _securityService.hasSecurityHint();
    if (!hasHint) {
      if (mounted) {
        CustomToast.show(context, '未设置密码提示，无法找回', isError: true);
      }
      return;
    }

    final question = await _securityService.getSecurityQuestion();
    if (!mounted) return;
    setState(() {
      _securityQuestion = question;
      _mode = _DialogMode.forgotPassword;
      _pin = '';
      _answerController.clear();
    });
  }

  Future<void> _verifySecurityAnswer() async {
    final answer = _answerController.text.trim();
    if (answer.isEmpty) {
      CustomToast.show(context, '请输入答案', isError: true);
      return;
    }

    final isValid = await _securityService.verifySecurityAnswer(answer);
    await _checkLockoutStatus();
    if (!mounted) return;

    if (isValid) {
      // 答案正确：进入重置流程，但不要在此处清除“输错 5 次”的锁定记录。
      // 需求：只有当用户真正设置了新密码后，才清除锁定状态；若用户中途关闭，倒计时仍应生效。
      // 清除本地锁定状态和倒计时
      _countdownTimer?.cancel();
      if (mounted) {
        CustomToast.show(context, '验证成功，请设置新密码（取消仍需原密码）');
        setState(() {
          _mode = _DialogMode.resetPin;
          _pin = '';
          _firstPin = null;
          _answerController.clear();
          _lockUntil = null;
          _hintLockUntil = null;
          _remainingAttempts = 5;
        });
      }
    } else {
      if (_hintLockUntil != null) {
        CustomToast.show(context, '答案错误次数过多，请稍后重试', isError: true);
      } else {
        CustomToast.show(context, '答案错误', isError: true);
      }
      _triggerError();
    }
  }

  @override
  void didUpdateWidget(PinCodeDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 当对话框重新打开时，刷新锁定状态
    if (!widget.isSettingPin) {
      _checkLockoutStatus();
    }
  }

  void _triggerError() {
    HapticFeedback.heavyImpact();
    _shakeController.forward().then((_) => _shakeController.reset());
    // 不在这里显示 Toast，由调用方根据具体情况显示
    // 只清空 PIN
    setState(() {
      _pin = '';
    });
  }

  String get _displayTitle {
    if (widget.title != null && _mode == _DialogMode.enterPin) {
      return widget.title!;
    }

    switch (_mode) {
      case _DialogMode.enterPin:
        return widget.isSettingPin ? '请设置6位安全密码' : '请输入安全密码';
      case _DialogMode.confirmPin:
        return '请再次确认密码';
      case _DialogMode.setHint:
        return '设置密码提示';
      case _DialogMode.forgotPassword:
        return '验证密码提示';
      case _DialogMode.resetPin:
        return '请设置新密码';
      case _DialogMode.resetConfirm:
        return '请再次确认新密码';
    }
  }

  void _returnToPin() {
    setState(() {
      _mode = _DialogMode.enterPin;
      _answerController.clear();
    });
  }

  @override
  Widget build(BuildContext context) => _buildDialog(context);
}
