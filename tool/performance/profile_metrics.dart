import 'dart:math' as math;

/// 最近秩分位数；UI 与 raster 分别评估，不把并行阶段耗时相加。
Map<String, Object> summarizeFrames(
    Iterable<Duration> durations, double budgetMs) {
  final samples = durations
      .map((duration) => duration.inMicroseconds / 1000)
      .toList(growable: false)
    ..sort();
  double percentile(double value) =>
      samples[math.max(0, (samples.length * value).ceil() - 1)];
  return {
    'p50_ms': percentile(0.5),
    'p95_ms': percentile(0.95),
    'max_ms': samples.last,
    'over_budget_frames': samples.where((value) => value > budgetMs).length,
  };
}
