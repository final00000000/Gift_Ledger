# 性能基准

这些基准使用虚构数据，显式运行，不属于常规 `*_test.dart` 测试发现。
常规计算和数据库案例使用 1 千、1 万、5 万条记录，联系人为记录数的
十分之一，最多 5 千人。计算与常规查询预热 2 次、采样 7 次，输出最小值、
中位数、最大值。SQLite 压测文件另含 100 万条记录案例，查询预热 1 次、
采样 3 次，并输出批量生成、分页、最近记录、年度聚合和统计概览结果。

```powershell
flutter test --no-pub --concurrency=1 --reporter expanded test/performance/ledger_stress_benchmark.dart
flutter test --no-pub --concurrency=1 --reporter expanded test/performance/privacy_list_stress_benchmark.dart
```

顺序执行基准，避免与构建、测试争用资源。常规案例和隐私案例各设 55 秒
测试超时；SQLite 百万条案例设 10 分钟测试超时，因此完整的
`ledger_stress_benchmark.dart` 进程也要允许最多 10 分钟。可用
`--dart-define=PERF_LABEL=before`
或 `after` 标记版本；所有可机读结果行以 `PERF_RESULT ` 开头，后接 JSON。

## 测量范围

- `ledger_stress_benchmark.dart`：调用实际记录筛选与统计快照服务；用临时 SQLite
  文件、实际生产建表和索引测批量写入、全量读取、最近 20 条、年度聚合、单联系人查询。
  百万条案例使用 SQLite 生成虚构数据并检查分页、统计概览及查询计划。测试通过
  FFI 在宿主进程访问数据库，不覆盖 Android 平台通道成本。
- `privacy_list_stress_benchmark.dart`：真实记录页加载大数据，检查卡片惰性创建；
  连续切换隐私状态 30 次，记录测试框架 pump 耗时、页面/卡片重建数和数据读取次数。
  断言隐藏后姓名不可见，切换不会重新查询数据或重建整个记录页。

## 如何解释

这些是 Windows 宿主机 `flutter test` 调试运行的测量，不是真机 Profile 性能。
不得把 `pump` 耗时换算成 FPS，也不得据此承诺 Android 冷启动耗时、GPU 帧率或耗电。
`rss_bytes` 是包含 Flutter 测试运行时的整个进程驻留内存快照，不是账本独占内存、
峰值内存或内存泄漏结论。首次页面加载和批量插入是单次观测，不与采样中位数混用。

数据库测试只在系统临时目录新建随机 `gift_ledger_perf_` 目录，结束后关闭并清理，
不会访问正常应用数据库。耗时只用于记录基线，不设置依赖机器速度的硬性通过阈值；
正确性、隐私覆盖、惰性加载和查询次数使用确定性断言。

真机阶段应另行用 Profile 构建测滚动 UI/raster 帧时间、冷启动和前后台切换。

## Windows Profile 页面压测

```powershell
flutter run --profile --no-pub -d windows -t tool/performance/profile_app.dart
```

此独立入口不启动主应用服务，使用虚构数据和真实 `RecordListScreen`，不会打开用户库。
1 千、1 万、5 万条记录依次完成 4 次自动滚动、20 次隐私切换，总采样过程约 20 秒，
结束后自动退出。Windows 首次编译时间另计，可能超过 60 秒。

每个阶段输出 `PERF_PROFILE ` 加 JSON，记录真实 `FrameTiming` 的 UI/raster
p50、p95、最大耗时及超过显示器单帧预算的帧数，以及整个进程 RSS、假存储读取次数。
采集前先等待页面加载和入场动画完成，阶段结束等待 400ms 接收尾帧回调。
它测量的是宿主机 Windows Profile 页面表现，不覆盖 Android 真机、数据库 I/O、
冷启动或耗电，也不应将整个进程 RSS 解释为账本专属内存或峰值内存。
