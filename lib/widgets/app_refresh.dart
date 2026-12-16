import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'refresh/flow_refresh_indicator.dart';

/// 双轨刷新：逻辑拖动距离同时驱动视觉展开与触发，保留原列表状态。
class AppRefresh extends StatefulWidget {
  const AppRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.edgeOffset = 0,
    this.isActive,
  });

  static const physics =
      AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics());
  static const triggerDistance = 96.0;

  final RefreshCallback onRefresh;
  final Widget child;
  final double edgeOffset;
  final bool Function()? isActive;

  @override
  State<AppRefresh> createState() => AppRefreshState();
}

class AppRefreshState extends State<AppRefresh>
    with SingleTickerProviderStateMixin {
  static const _refreshAction = CustomSemanticsAction(label: '刷新内容');
  final _phase = ValueNotifier(FlowRefreshPhase.idle);
  late final _reveal = AnimationController(
    vsync: this,
    upperBound: 1.45,
    duration: const Duration(milliseconds: 180),
  );
  Future<void>? _pending;
  double _dragDistance = 0;
  bool _tracking = false;
  bool _hapticSent = false;
  int _cycle = 0;

  bool get _active =>
      TickerMode.of(context) && (widget.isActive?.call() ?? true);
  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  Future<void> show() {
    if (!mounted || !_active) return Future.value();
    if (_pending != null) return _pending!;
    _tracking = false;
    final cycle = ++_cycle;
    final completion = Completer<void>();
    _pending = completion.future;
    _phase.value = FlowRefreshPhase.loading;
    _animateReveal(1);
    unawaited(_performRefresh(completion, cycle));
    return completion.future;
  }

  Future<void> _performRefresh(Completer<void> completion, int cycle) async {
    var success = false;
    try {
      await widget.onRefresh();
      success = true;
    } catch (_) {
      if (mounted && _active && (ModalRoute.of(context)?.isCurrent ?? true)) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          content: const Text('刷新失败，请重试'),
          action: SnackBarAction(
            label: '重试',
            onPressed: () {
              if (mounted) unawaited(show());
            },
          ),
        ));
      }
    } finally {
      _pending = null;
      completion.complete();
      if (mounted && cycle == _cycle) _finish(success, cycle);
    }
  }

  void _finish(bool success, int cycle) {
    if (!_active || _reduceMotion) {
      _phase.value = FlowRefreshPhase.idle;
      _reveal.value = 0;
      return;
    }
    if (success) {
      _phase.value = FlowRefreshPhase.success;
    } else {
      _dismiss();
    }
  }

  void _onVisualCompleted(int cycle) {
    if (mounted &&
        cycle == _cycle &&
        _phase.value == FlowRefreshPhase.success) {
      _dismiss();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clearHiddenFeedback();
  }

  @override
  void didUpdateWidget(covariant AppRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    _clearHiddenFeedback();
  }

  void _clearHiddenFeedback() {
    final cycle = _cycle;
    if (_active) {
      if (_pending != null && _reveal.value == 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _active && cycle == _cycle && _pending != null) {
            _animateReveal(1);
          }
        });
      }
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _active || cycle != _cycle) return;
      _tracking = false;
      _dragDistance = 0;
      _reveal.value = 0;
      if (_pending == null) _phase.value = FlowRefreshPhase.idle;
    });
  }

  void _animateReveal(double value) {
    if (_reduceMotion || !_active) {
      _reveal.value = value;
    } else {
      unawaited(_reveal.animateTo(value, curve: Curves.easeOutCubic));
    }
  }

  void _dismiss() {
    _tracking = false;
    _dragDistance = 0;
    _animateReveal(0);
  }

  bool _onScroll(ScrollNotification event) {
    if (event.depth != 0 ||
        event.metrics.axisDirection != AxisDirection.down ||
        !_active ||
        _pending != null) {
      return false;
    }
    if (event is ScrollStartNotification) {
      // 从列表中部开始的手势也要跟踪，才能在同一手势回到顶部后接续下拉刷新。
      _tracking = event.dragDetails != null;
      if (_tracking) {
        _cycle++;
        _hapticSent = false;
        _dragDistance = 0;
        _reveal.stop();
        _reveal.value = 0;
        _phase.value = FlowRefreshPhase.pulling;
      }
    } else if (_tracking && event is ScrollEndNotification) {
      _tracking = false;
      if (_dragDistance >= AppRefresh.triggerDistance) {
        unawaited(show());
      } else {
        _dismiss();
      }
    } else if (_tracking) {
      if (event.metrics.extentBefore > 0 &&
          event is ScrollUpdateNotification &&
          (event.dragDetails?.primaryDelta ?? 0) < 0) {
        _dismiss();
        return false;
      }
      // 只计入顶部边界外的距离。列表回顶、展开吸附标题的位移不属于下拉刷新。
      final delta = event is OverscrollNotification &&
              event.dragDetails != null &&
              event.metrics.extentBefore == 0
          ? -event.overscroll
          : 0.0;
      _dragDistance =
          (_dragDistance + delta).clamp(0, AppRefresh.triggerDistance * 1.45);
      final progress = _dragDistance / AppRefresh.triggerDistance;
      final armed = progress >= 1;
      _phase.value = armed ? FlowRefreshPhase.armed : FlowRefreshPhase.pulling;
      _reveal.value = progress;
      if (armed && !_hapticSent) {
        _hapticSent = true;
        if (!_reduceMotion) unawaited(HapticFeedback.selectionClick());
      }
    }
    return false;
  }

  @override
  void dispose() {
    _reveal.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f5): () => unawaited(show())
        },
        child: Semantics(
          customSemanticsActions: {_refreshAction: () => unawaited(show())},
          child: Stack(children: [
            NotificationListener<OverscrollIndicatorNotification>(
              onNotification: (event) {
                event.disallowIndicator();
                return false;
              },
              child: Listener(
                onPointerCancel: (_) {
                  if (_tracking) _dismiss();
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: widget.child,
                ),
              ),
            ),
            AnimatedBuilder(
              animation: Listenable.merge([_reveal, _phase]),
              builder: (context, _) {
                final progress = _reveal.value;
                final cycle = _cycle;
                if (progress <= 0 || !_active) return const SizedBox.shrink();
                return Positioned(
                  top: widget.edgeOffset + 4,
                  left: 0,
                  right: 0,
                  child: Transform.translate(
                      offset: Offset(
                          0,
                          32 *
                              Curves.easeOutCubic
                                  .transform((progress / 1.45).clamp(0, 1))),
                      child: IgnorePointer(
                          child: Center(
                              child: Opacity(
                        opacity: (progress * 3).clamp(0, 1),
                        child: Semantics(
                          liveRegion: true,
                          label: switch (_phase.value) {
                            FlowRefreshPhase.loading => '正在刷新',
                            FlowRefreshPhase.armed => '松开刷新',
                            FlowRefreshPhase.success => '刷新完成',
                            _ => '下拉刷新',
                          },
                          child: RepaintBoundary(
                              child: FlowRefreshIndicator(
                            phase: _phase.value,
                            progress: progress,
                            reduceMotion: _reduceMotion,
                            animationId: cycle,
                            onCompleted: () => _onVisualCompleted(cycle),
                          )),
                        ),
                      )))),
                );
              },
            ),
          ]),
        ),
      );
}
