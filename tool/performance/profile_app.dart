import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:gift_ledger/models/gift.dart';
import 'package:gift_ledger/models/guest.dart';
import 'package:gift_ledger/screens/record_list_screen.dart';
import 'package:gift_ledger/services/security_service.dart';
import 'package:gift_ledger/theme/app_theme.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'benchmark_fixtures.dart';
import 'profile_metrics.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kProfileMode) {
    throw StateError('请使用 --profile 运行性能入口，避免误报调试模式结果。');
  }
  await initializeDateFormatting('zh_CN');
  runApp(const _ProfileApp());
}

class _ProfileApp extends StatelessWidget {
  const _ProfileApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const _BenchmarkRunner(),
      );
}

class _BenchmarkRunner extends StatefulWidget {
  const _BenchmarkRunner();

  @override
  State<_BenchmarkRunner> createState() => _BenchmarkRunnerState();
}

class _BenchmarkRunnerState extends State<_BenchmarkRunner> {
  final _security = SecurityService();
  _ProfileStorage? _storage;
  GlobalKey _pageKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    try {
      for (final count in [1000, 10000, 50000]) {
        await _runSize(count);
      }
      debugPrintSynchronously('PERF_PROFILE_DONE');
      // 留出 VM 日志事件送达 flutter run 的时间，然后关闭专用测试进程。
      await Future<void>.delayed(const Duration(milliseconds: 300));
      exit(0);
    } catch (error, stack) {
      debugPrintSynchronously('PERF_PROFILE_ERROR $error\n$stack');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      exit(1);
    }
  }

  Future<void> _runSize(int count) async {
    final storage = _ProfileStorage(BenchmarkFixture(count));
    _security.isUnlocked.value = true;
    setState(() {
      _storage = storage;
      _pageKey = GlobalKey();
    });
    // 先完成数据加载与入场动画，再采集稳定滚动和隐私切换帧。
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    final position = _findPosition(_pageKey.currentContext!);
    if (position == null) throw StateError('没有找到真实记录页的滚动位置');
    await _measureFrames('scroll', storage, () async {
      for (var index = 0; index < 4; index++) {
        final offset =
            index.isEven ? math.min(2500.0, position.maxScrollExtent) : 0.0;
        await position.animateTo(offset,
            duration: const Duration(milliseconds: 700), curve: Curves.linear);
      }
    });
    final giftReads = storage.giftReads;
    final guestReads = storage.guestReads;
    await _measureFrames('privacy_toggle', storage, () async {
      for (var index = 0; index < 20; index++) {
        _security.isUnlocked.value ? _security.lock() : _security.unlock();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    if (storage.giftReads != giftReads || storage.guestReads != guestReads) {
      throw StateError('隐私切换触发了额外数据读取');
    }
  }

  Future<void> _measureFrames(
    String phase,
    _ProfileStorage storage,
    Future<void> Function() action,
  ) async {
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> timings) => frames.addAll(timings);
    SchedulerBinding.instance.addTimingsCallback(onTimings);
    final watch = Stopwatch()..start();
    try {
      await action();
      // FrameTiming 可能批量回调；等待尾帧，避免遗漏最后一次切换。
      await Future<void>.delayed(const Duration(milliseconds: 400));
    } finally {
      watch.stop();
      SchedulerBinding.instance.removeTimingsCallback(onTimings);
    }
    if (frames.isEmpty) throw StateError('$phase 没有收到 FrameTiming');
    if (!mounted) return;
    final refreshRate = View.of(context).display.refreshRate;
    _emitFrames(phase, storage, frames, refreshRate, watch.elapsedMilliseconds);
  }

  @override
  Widget build(BuildContext context) => _storage == null
      ? const Scaffold(body: Center(child: CircularProgressIndicator()))
      : RecordListScreen(key: _pageKey, storageService: _storage);
}

ScrollPosition? _findPosition(BuildContext root) {
  ScrollPosition? result;
  void visit(Element element) {
    if (result != null) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      final state = element.state as ScrollableState;
      if (axisDirectionToAxis(state.axisDirection) == Axis.vertical) {
        result = state.position;
        return;
      }
    }
    element.visitChildren(visit);
  }

  (root as Element).visitChildren(visit);
  return result;
}

void _emitFrames(
  String phase,
  _ProfileStorage storage,
  List<FrameTiming> frames,
  double refreshRate,
  int elapsedMilliseconds,
) {
  final budgetMs = 1000 / (refreshRate > 0 ? refreshRate : 60);
  debugPrintSynchronously('PERF_PROFILE ${jsonEncode({
        'label':
            const String.fromEnvironment('PERF_LABEL', defaultValue: 'current'),
        'timestamp_utc': DateTime.now().toUtc().toIso8601String(),
        'runtime': 'flutter_profile',
        'platform': Platform.operatingSystem,
        'records': storage.fixture.gifts.length,
        'phase': phase,
        'elapsed_ms_including_flush': elapsedMilliseconds,
        'display_refresh_hz': refreshRate,
        'frame_budget_ms': budgetMs,
        'frame_count': frames.length,
        'ui': summarizeFrames(
            frames.map((frame) => frame.buildDuration), budgetMs),
        'raster': summarizeFrames(
            frames.map((frame) => frame.rasterDuration), budgetMs),
        'rss_bytes': ProcessInfo.currentRss,
        'gift_reads': storage.giftReads,
        'guest_reads': storage.guestReads,
      })}');
}

class _ProfileStorage implements RecordListStorage {
  _ProfileStorage(this.fixture);

  final BenchmarkFixture fixture;
  int giftReads = 0;
  int guestReads = 0;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  Future<List<Gift>> getAllGifts() async {
    giftReads++;
    return fixture.gifts;
  }

  @override
  Future<List<Guest>> getAllGuests() async {
    guestReads++;
    return fixture.guests;
  }

  @override
  Future<int> deleteGift(int id) async => throw UnsupportedError('压测禁止修改数据');
}
