import 'ledger/ledger_design.dart';
import 'package:flutter/material.dart';

/// 应用内确认、编辑和说明弹窗共用的精致卡片容器。
/// 支持内容在顶部时整块向下滑动关闭，避免只能点顶部按钮关闭。
class AppDialog extends StatefulWidget {
  const AppDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const [],
    this.shape,
    this.contentPadding = const EdgeInsets.fromLTRB(22, 4, 22, 20),
    this.enableSwipeToDismiss = true,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget> actions;
  final ShapeBorder? shape;
  final EdgeInsetsGeometry contentPadding;
  final bool enableSwipeToDismiss;

  @override
  State<AppDialog> createState() => _AppDialogState();
}

class _AppDialogState extends State<AppDialog>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _snapBackController;
  Animation<double>? _snapBackAnimation;

  double _dragOffset = 0;
  bool _isDraggingToDismiss = false;
  int? _activePointer;
  Offset? _lastPointerPosition;
  double _lastDeltaY = 0;
  int _lastEventMicros = 0;
  double _velocityY = 0;

  static const double _dismissDistance = 88;
  static const double _dismissVelocity = 650;

  @override
  void initState() {
    super.initState();
    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addListener(() {
        if (_snapBackAnimation != null && mounted) {
          setState(() => _dragOffset = _snapBackAnimation!.value);
        }
      });
  }

  @override
  void dispose() {
    _snapBackController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool get _isContentAtTop =>
      !_scrollController.hasClients || _scrollController.offset <= 0.5;

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enableSwipeToDismiss || _activePointer != null) return;
    _snapBackController.stop();
    _activePointer = event.pointer;
    _lastPointerPosition = event.position;
    _lastEventMicros = event.timeStamp.inMicroseconds;
    _lastDeltaY = 0;
    _velocityY = 0;
    _isDraggingToDismiss = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (!widget.enableSwipeToDismiss || event.pointer != _activePointer) return;
    final previous = _lastPointerPosition;
    _lastPointerPosition = event.position;
    if (previous == null) return;

    final dx = event.position.dx - previous.dx;
    final dy = event.position.dy - previous.dy;
    final dtMicros = event.timeStamp.inMicroseconds - _lastEventMicros;
    _lastEventMicros = event.timeStamp.inMicroseconds;
    if (dtMicros > 0) {
      _velocityY = dy / (dtMicros / 1000000.0);
    }
    _lastDeltaY = dy;

    if (!_isDraggingToDismiss) {
      if (dy > 2 && dy.abs() > dx.abs() * 1.15 && _isContentAtTop) {
        _isDraggingToDismiss = true;
        FocusManager.instance.primaryFocus?.unfocus();
      } else {
        return;
      }
    }

    final next = (_dragOffset + dy).clamp(0.0, 260.0);
    if (next != _dragOffset) {
      setState(() => _dragOffset = next);
    }
  }

  void _handlePointerFinish(int pointer) {
    if (pointer != _activePointer) return;
    _activePointer = null;
    _lastPointerPosition = null;
    if (!_isDraggingToDismiss) return;
    _isDraggingToDismiss = false;

    final shouldDismiss = _dragOffset >= _dismissDistance ||
        (_dragOffset >= 32 &&
            _lastDeltaY >= 0 &&
            _velocityY >= _dismissVelocity);
    if (shouldDismiss) {
      Navigator.of(context).maybePop();
      return;
    }

    _snapBackAnimation = Tween<double>(begin: _dragOffset, end: 0).animate(
      CurvedAnimation(parent: _snapBackController, curve: Curves.easeOutCubic),
    );
    _snapBackController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttonTextStyle = theme.textTheme.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ) ??
        const TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    final dialogTheme = theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LedgerColors.of(context).red,
          foregroundColor: LedgerColors.of(context).onRed,
          elevation: 0,
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          textStyle: buttonTextStyle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: LedgerColors.of(context).ink,
          minimumSize: const Size(64, 44),
          side: BorderSide(color: LedgerColors.of(context).line),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          textStyle: buttonTextStyle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          backgroundColor: LedgerColors.of(context).inset,
          foregroundColor: LedgerColors.of(context).ink,
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          textStyle: buttonTextStyle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );

    final progress = (_dragOffset / 240).clamp(0.0, 1.0);
    final opacity = (1.0 - progress * 0.45).clamp(0.45, 1.0);
    final scale = 1.0 - progress * 0.03;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: (e) => _handlePointerFinish(e.pointer),
      onPointerCancel: (e) => _handlePointerFinish(e.pointer),
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: Dialog(
              backgroundColor: LedgerColors.of(context).surface,
              surfaceTintColor: Colors.transparent,
              elevation: 6,
              shadowColor: const Color(0x14000000),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              clipBehavior: Clip.antiAlias,
              shape: widget.shape ??
                  RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: LedgerColors.of(context).line),
                  ),
              child: Theme(
                data: dialogTheme,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.enableSwipeToDismiss)
                        Center(
                          child: Container(
                            margin: const EdgeInsets.only(top: 10),
                            width: 32,
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: LedgerColors.of(context)
                                  .muted
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          widget.enableSwipeToDismiss ? 12 : 20,
                          14,
                          10,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: DefaultTextStyle.merge(
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: LedgerColors.of(context).ink,
                                  height: 1.35,
                                  letterSpacing: -0.2,
                                ),
                                child: widget.title ?? const SizedBox.shrink(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: '关闭',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                backgroundColor: LedgerColors.of(context).inset,
                                foregroundColor: LedgerColors.of(context).muted,
                                shape: const CircleBorder(),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ],
                        ),
                      ),
                      if (widget.content != null)
                        Flexible(
                          child: IgnorePointer(
                            ignoring: _isDraggingToDismiss,
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              physics: _isDraggingToDismiss
                                  ? const NeverScrollableScrollPhysics()
                                  : const ClampingScrollPhysics(),
                              padding: widget.contentPadding,
                              child: DefaultTextStyle.merge(
                                style: TextStyle(
                                  fontSize: 14.5,
                                  height: 1.6,
                                  color: LedgerColors.of(context).muted,
                                ),
                                child: widget.content!,
                              ),
                            ),
                          ),
                        ),
                      if (widget.actions.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final textScale =
                                  MediaQuery.textScalerOf(context).scale(14) /
                                      14;
                              final useSplitRow = widget.actions.length == 2 &&
                                  constraints.maxWidth >= 250 &&
                                  textScale <= 1.25;
                              if (useSplitRow) {
                                return Row(
                                  children: [
                                    Expanded(child: widget.actions[0]),
                                    const SizedBox(width: 10),
                                    Expanded(child: widget.actions[1]),
                                  ],
                                );
                              }
                              return Wrap(
                                alignment: WrapAlignment.end,
                                spacing: 10,
                                runSpacing: 8,
                                children: widget.actions,
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
