part of 'flow_refresh_indicator.dart';

@immutable
class _FlowPose {
  const _FlowPose({
    required this.width,
    required this.height,
    required this.cycle,
    required this.trail,
  });

  factory _FlowPose.pulled(double progress) {
    final stretch = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    return _FlowPose(
      width: 18 + 25 * stretch,
      height: 2 + 7 * stretch,
      cycle: 0.125 + (1 - stretch) * 0.17,
      trail: 0.08 + stretch * 0.19,
    );
  }

  final double width;
  final double height;
  final double cycle;
  final double trail;

  _FlowPose flowing(double position, double time) {
    final breath = math.sin(time * math.pi * 2) * 0.025;
    return _FlowPose(
      width: width * (1 + breath),
      height: height * (1 + breath),
      cycle: position,
      trail: trail,
    );
  }

  _FlowPose finishing(double time) {
    final gather =
        Curves.easeInOutCubic.transform(((time - 0.28) / 0.5).clamp(0.0, 1.0));
    // 初始速度接近加载的轨道速度，再自然减速，避免成功瞬间跳点。
    final drift = 0.22 * (1 - math.pow(1 - time, 2));
    return _FlowPose(
      width: width * (1 - gather),
      height: height * (1 - gather),
      cycle: cycle + drift,
      trail: trail * (1 - gather * 0.8),
    );
  }
}

class _FlowTrackPainter extends CustomPainter {
  _FlowTrackPainter({
    required this.phase,
    required this.progress,
    required this.colors,
    required this.motion,
    required this.completion,
    required this.loadingOrigin,
    required this.successSource,
    required Listenable repaint,
  }) : super(repaint: repaint);

  static const _trackSegments = 80;
  static const _trailSegments = 20;
  final FlowRefreshPhase phase;
  final double progress;
  final AppColors colors;
  final Animation<double> motion;
  final Animation<double> completion;
  final double loadingOrigin;
  final _FlowPose successSource;

  @override
  void paint(Canvas canvas, Size size) {
    if (phase == FlowRefreshPhase.idle) return;
    final center = size.center(Offset.zero);
    final finished = phase == FlowRefreshPhase.success;
    final time = finished ? completion.value : 0.0;
    final pose = finished ? successSource.finishing(time) : _currentPose();
    final opacity = finished
        ? 1 -
            Curves.easeInCubic.transform(((time - 0.4) / 0.38).clamp(0.0, 1.0))
        : 1.0;
    if (opacity > 0) _drawOrbit(canvas, center, pose, opacity);
    if (finished) {
      final stroke =
          Curves.easeOutCubic.transform(((time - 0.58) / 0.42).clamp(0.0, 1.0));
      _drawCheck(canvas, center, stroke);
    }
  }

  _FlowPose _currentPose() {
    final pose = _FlowPose.pulled(progress);
    return phase == FlowRefreshPhase.loading
        ? pose.flowing(loadingOrigin + motion.value, motion.value)
        : pose;
  }

  void _drawOrbit(
      Canvas canvas, Offset center, _FlowPose pose, double opacity) {
    Offset point(double t) => _point(center, pose.width, pose.height, t);
    canvas.drawPath(
      _track(point),
      Paint()
        ..color = colors.textSecondary.withValues(alpha: 0.22 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    _drawTrail(canvas, point, pose.cycle, pose.trail, colors.primary, opacity);
    _drawTrail(
        canvas, point, pose.cycle + 0.5, pose.trail, colors.accent, opacity);
    final radius = 2.8 * (0.7 + 0.3 * opacity);
    canvas.drawCircle(point(pose.cycle), radius,
        Paint()..color = colors.primary.withValues(alpha: opacity));
    canvas.drawCircle(point(pose.cycle + 0.5), radius,
        Paint()..color = colors.accent.withValues(alpha: opacity));
  }

  Offset _point(Offset center, double width, double height, double t) {
    final angle = t * math.pi * 2;
    return center +
        Offset(math.cos(angle) * width, math.sin(angle * 2) * height);
  }

  Path _track(Offset Function(double) point) {
    final start = point(0);
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 1; i <= _trackSegments; i++) {
      final position = point(i / _trackSegments);
      path.lineTo(position.dx, position.dy);
    }
    return path;
  }

  void _drawTrail(Canvas canvas, Offset Function(double) point, double head,
      double length, Color color, double opacity) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _trailSegments; i++) {
      final fraction = i / _trailSegments;
      paint
        ..color = color.withValues(alpha: (0.18 + 0.82 * fraction) * opacity)
        ..strokeWidth = 1.3 + fraction * 0.8;
      canvas.drawLine(
        point(head - length + length * fraction),
        point(head - length + length * (i + 1) / _trailSegments),
        paint,
      );
    }
  }

  void _drawCheck(Canvas canvas, Offset center, double progress) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(center.dx - 9, center.dy)
      ..lineTo(center.dx - 2.5, center.dy + 6)
      ..lineTo(center.dx + 10, center.dy - 7);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = colors.success
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _FlowTrackPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.progress != progress ||
      oldDelegate.colors != colors ||
      oldDelegate.loadingOrigin != loadingOrigin ||
      oldDelegate.successSource != successSource;
}
