# 真实页面截图

`ledger_fixture.dart` 提供纯虚构联系人、活动、备份与内存凭证，供
`test/ledger/visual_capture.dart` 使用。页面复用生产 screen，不读取用户账本。

## 生成截图

在项目根目录运行：

```powershell
flutter test --no-pub --concurrency=1 --reporter expanded test/ledger/visual_capture.dart
```

该文件不使用 `*_test.dart` 命名，必须显式运行，不会加入普通 `flutter test`。
每个尺寸案例设置 55 秒超时，批量执行时还应设置外层 60 秒进程上限。

默认加载 Windows 的 `C:/Windows/Fonts/msyh.ttc`。其他环境需通过进程环境变量
`LEDGER_VISUAL_FONT` 指向可用的中文 TTF/TTC 字体；`LEDGER_CAPTURE_DIR` 可覆盖输出目录。
截图字体仅用于验证，不会复制到应用或形成联网字体依赖。

`LEDGER_VISUAL_THEME` 支持 `light`（默认）或 `dark`，选择对应生产主题。
双模式截图应指定不同输出目录，避免覆盖：

```powershell
$env:LEDGER_VISUAL_THEME = 'dark'
$env:LEDGER_CAPTURE_DIR = 'build/dark-mode/dark'
flutter test --no-pub --concurrency=1 --reporter expanded test/ledger/visual_capture.dart
$env:LEDGER_VISUAL_THEME = 'light'
$env:LEDGER_CAPTURE_DIR = 'build/dark-mode/light'
flutter test --no-pub --concurrency=1 --reporter expanded test/ledger/visual_capture.dart
```

默认输出到 `build/ui-redraw/after/`，该目录受 Git 忽略，截图不随代码提交。
每种尺寸捕获 11 个状态，共 33 张：

- 390×844，正常字号。
- 320×844，1.5 倍字号。
- 1280×900，正常字号。

覆盖联系人列表、往来档案、活动簿、活动核账、名单输入／核对、恢复选择／预检／完成、
凭证空态／有图状态。示例图片明确标注为演示凭证，不是真实交易记录。

文件名采用 `场景-宽度.png`，例如 `contact-detail-390.png`、
`reconciliation-320.png`、`attachments-filled-1280.png`。
验证入口会先检查布局异常，再写入 PNG；截图不能代替隐私、数据库或真机性能测试。

## 历史浏览器验证

本轮一次性 Web 存储探针及其构建目录已清理，不作为产品入口保留。
双标签并发、过期预检和旧联系人身份验证结果见
[浏览器验证记录](../performance/results/ledger-web-concurrency-2026-11-29.json)。
可维护的 Web 存储回归保留在 `test/ledger/storage_web_test.dart`；
宿主机 mock 回归通过不等同再次完成了真实浏览器多标签验证。
