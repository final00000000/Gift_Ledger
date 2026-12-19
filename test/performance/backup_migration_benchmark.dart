import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gift_ledger/services/backup/backup_planner.dart';

import '../../tool/performance/benchmark_fixtures.dart';
import 'benchmark_measurements.dart';

// 使用虚构数据显式运行，不加入常规单元测试发现。
void main() {
  const planner = BackupPlanner();
  for (final size in [1000, 10000, 50000]) {
    for (final legacy in [false, true]) {
      for (final repeated in [false, true]) {
        final format = legacy ? 'legacy' : 'stable';
        final scenario = repeated ? 'repeated' : 'first';
        test('备份预检 $size 条 $format $scenario', () {
          final fixture = BenchmarkFixture(size);
          final input = {
            'version': legacy ? '2.0' : 3,
            'guests': [
              for (final guest in fixture.guests)
                {
                  ...guest.toMap(),
                  if (!legacy) 'stableId': 'perf-guest-${guest.id}',
                },
            ],
            'eventBooks': <Map<String, dynamic>>[],
            'gifts': [
              for (final gift in fixture.gifts)
                {
                  ...gift.toMap(),
                  if (!legacy) 'stableId': 'perf-gift-${gift.id}',
                },
            ],
          };
          final bytes = utf8.encode(jsonEncode(input));
          final empty = {
            'version': 3,
            'guests': <Map<String, dynamic>>[],
            'eventBooks': <Map<String, dynamic>>[],
            'gifts': <Map<String, dynamic>>[],
          };
          final current =
              repeated ? planner.preview(bytes, empty).mergedSnapshot : empty;
          final result = measureSync(() => planner.preview(bytes, current));
          expect(result.value.errors, isEmpty);
          expect(result.value.newGifts, repeated ? 0 : size);
          expect(result.value.newGuests, repeated ? 0 : fixture.guests.length);
          expect(result.value.duplicates,
              repeated ? size + fixture.guests.length : 0);
          emitBenchmark('backup_preview_${format}_$scenario', size, {
            'preview': result.summary,
            'backup_bytes': bytes.length,
          });
        }, timeout: const Timeout(Duration(seconds: 55)));
      }
    }
  }
}
