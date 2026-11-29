import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class BenchmarkMeasurement<T> {
  const BenchmarkMeasurement(this.value, this.samples);

  final T value;
  final List<int> samples;

  Map<String, Object> get summary {
    final sorted = [...samples]..sort();
    return {
      'samples': sorted.length,
      'min_ms': sorted.first / 1000,
      'median_ms': sorted[sorted.length ~/ 2] / 1000,
      'max_ms': sorted.last / 1000,
    };
  }
}

BenchmarkMeasurement<T> measureSync<T>(T Function() operation) {
  var result = operation();
  result = operation();
  final samples = <int>[];
  for (var index = 0; index < 7; index++) {
    final watch = Stopwatch()..start();
    result = operation();
    watch.stop();
    samples.add(watch.elapsedMicroseconds);
  }
  return BenchmarkMeasurement(result, samples);
}

Future<BenchmarkMeasurement<T>> measureAsync<T>(
  Future<T> Function() operation,
) async {
  var result = await operation();
  result = await operation();
  final samples = <int>[];
  for (var index = 0; index < 7; index++) {
    final watch = Stopwatch()..start();
    result = await operation();
    watch.stop();
    samples.add(watch.elapsedMicroseconds);
  }
  return BenchmarkMeasurement(result, samples);
}

void emitBenchmark(String kind, int recordCount, Map<String, Object> metrics) {
  debugPrintSynchronously('PERF_RESULT ${jsonEncode({
        'kind': kind,
        'records': recordCount,
        'label':
            const String.fromEnvironment('PERF_LABEL', defaultValue: 'current'),
        'timestamp_utc': DateTime.now().toUtc().toIso8601String(),
        'platform': Platform.operatingSystem,
        'dart': Platform.version,
        'runtime': 'flutter_test_debug_host',
        'rss_bytes': ProcessInfo.currentRss,
        'metrics': metrics,
      })}');
}
