import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

part 'flow_refresh_painter.dart';

enum FlowRefreshPhase { idle, pulling, armed, loading, success }

/// 红金双轨连续流动、汇合并描出勾线；收尾动画不延迟业务读取。
class FlowRefreshIndicator extends StatefulWidget {
  const FlowRefreshIndicator({
    super.key,
    required this.phase,
    required this.progress,
    required this.reduceMotion,
    this.animationId = 0,
    this.onCompleted,
  });

  static const completionDuration = Duration(milliseconds: 480);

  final FlowRefreshPhase phase;
  final double progress;
  final bool reduceMotion;
  final int animationId;
  final VoidCallback? onCompleted;

  @override
  State<FlowRefreshIndicator> createState() => _FlowRefreshIndicatorState();
}

class _FlowRefreshIndicatorState extends State<FlowRefreshIndicator>
    with TickerProviderStateMixin {
  late final _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final _completion = AnimationController(
    vsync: this,
    duration: FlowRefreshIndicator.completionDuration,
  )..addStatusListener(_completionChanged);
  late final _repaint = Listenable.merge([_flow, _completion]);
  _FlowPose _successSource = _FlowPose.pulled(1);
  double _loadingOrigin = 0.125;
  bool _initialized = false;
  bool _completionQueued = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _changePhase(null);
    }
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant FlowRefreshIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase ||
        oldWidget.animationId != widget.animationId) {
      _changePhase(oldWidget);
    }
    _syncMotion();
  }

  _FlowPose _poseFor(FlowRefreshIndicator value) {
    if (value.phase == FlowRefreshPhase.success) {
      return _successSource.finishing(_completion.value);
    }
    final pose = _FlowPose.pulled(value.progress);
    if (value.phase != FlowRefreshPhase.loading) return pose;
    final time = _flow.value;
    return pose.flowing(_loadingOrigin + time, time);
  }

  void _changePhase(FlowRefreshIndicator? previous) {
    final source = previous == null
        ? _FlowPose.pulled(widget.progress)
        : _poseFor(previous);
    _generation++;
    _completionQueued = false;
    _completion.stop(canceled: false);
    if (widget.phase == FlowRefreshPhase.success) {
      // 极快的连续请求可能同帧 success→success，仍启动独立的完成过程。
      _successSource = previous?.phase == FlowRefreshPhase.success
          ? _FlowPose.pulled(widget.progress)
          : source;
      _flow.stop(canceled: false);
      _completion.value = 0;
    } else if (widget.phase == FlowRefreshPhase.loading) {
      _loadingOrigin = source.cycle;
      _flow.value = 0;
    } else {
      _flow.stop(canceled: false);
    }
  }

  void _syncMotion() {
    final active = TickerMode.of(context);
    if (widget.phase == FlowRefreshPhase.success) {
      if (widget.reduceMotion) {
        _completion.value = 1;
        _queueCompletion();
      } else if (active && !_completion.isAnimating && _completion.value < 1) {
        _completion.forward();
      } else if (!active) {
        _completion.stop(canceled: false);
      }
    }
    if (widget.phase == FlowRefreshPhase.loading &&
        !widget.reduceMotion &&
        active) {
      if (!_flow.isAnimating) _flow.repeat();
    } else {
      _flow.stop(canceled: false);
    }
  }

  void _completionChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _queueCompletion();
  }

  void _queueCompletion() {
    if (_completionQueued || widget.phase != FlowRefreshPhase.success) return;
    _completionQueued = true;
    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          generation == _generation &&
          widget.phase == FlowRefreshPhase.success) {
        widget.onCompleted?.call();
      }
    });
  }

  @override
  void dispose() {
    _flow.dispose();
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(
          key: const ValueKey('flow-refresh-indicator'),
          width: 112,
          height: 36,
          child: CustomPaint(
            painter: _FlowTrackPainter(
              phase: widget.phase,
              progress: widget.progress.clamp(0.0, 1.45),
              colors: AppColors.of(context),
              motion: _flow,
              completion: _completion,
              loadingOrigin: _loadingOrigin,
              successSource: _successSource,
              repaint: _repaint,
            ),
          ),
        ),
      );
}
