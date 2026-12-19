# 跨平台验证记录

## v2.0.0 验证（2026-12-18 至 2026-12-19）

本轮针对大账本访问、统计、备份恢复和旧格式迁移完成回归，并按 Android、Windows 和 Web 的可用环境执行验证。iOS 测试按本轮范围跳过。

| 平台/范围 | 验证结果 | 边界 |
| --- | --- | --- |
| Android | Android API 36 x86_64 模拟器从 `1.5.3+1050399` 覆盖升级到 `2.0.0+2000099`；应用成功启动，虚构联系人 `MigrationCheck_20261218` 及其 100 元记录保留。 | 模拟器验证，不代表实体 Android 设备覆盖。升级前后数据库副本和日志位于本机 `build/performance-2026-12-18/`。 |
| Windows | Release 构建通过；隔离启动 15 秒后进程 `Responding=True`，数据库预热完成；在临时工作目录创建的 SQLite 数据库有 0 条礼金记录。相关导出分支的宿主侧回归也通过。 | 工作目录及数据库均位于本机 `build/windows-smoke-2026-12-19/`，没有访问本机已有账本。未做交互式 UI 检查；隐藏进程未响应正常关窗请求，测试后结束了该隔离进程。 |
| Web | Web Release 构建通过。真实浏览器中直接调用生产 IndexedDB 存储实现，以 50,000 条虚构记录检查分页、筛选和汇总，结果正确；简单分页约 441 ms。 | 该探针不是 Flutter Chrome 测试套件，也不代表所有浏览器或账本设备的性能。 |
| iOS | 按本轮范围跳过本地构建与运行测试。 | 发布工作流仍将构建未签名 IPA，产物构建不代表平台测试通过。 |
| 自动化回归 | 全套 Flutter VM 单元与组件测试 553 项通过，其中包含备份恢复、迁移、Web 存储、统计、导出和 Windows 导出分支回归；22 项 Python 发布工具测试通过。 | Flutter Chrome 自动化测试运行器在处理 `GET /` 时因 `flutter_tools` 的 `_packageFilesHandler` 抛出 `Bad state: No element`，没有产生测试结果，该失败不计入通过项。 |
| 静态分析 | `flutter analyze --no-pub` 有 13 条 info，零 warning 和 error。 | 命令因 info 返回退出码 1，不能记为无提示通过。 |

### 50,000 条备份预检基准

使用 Windows 宿主机 Flutter 测试运行时、7 次采样中位数比较改动前后备份预检。记录均为虚构数据，不能当作 Android 真机表现。

| 场景 | 改动前 | 改动后 |
| --- | ---: | ---: |
| 稳定身份首次预检 | 4,585 ms | 3,438 ms |
| 稳定身份重复预检 | 9,896 ms | 6,272 ms |
| 旧身份首次预检 | 5,167 ms | 4,188 ms |
| 旧身份重复预检 | 10,448 ms | 7,446 ms |

原始基准日志为 `build/performance-2026-12-18/backup-before.log` 和 `backup-after.log`。该目录是本机验证产物，不纳入 Git 提交。

---

## 历史复查（2026-12-01）

以下保留 2026-12-01 的验证结果和当时的待办，仅供历史追溯。v2.0.0 的当前结果见上节。

当次针对分类与提醒弹窗、待处理清单导出、版本显示和凭证选图复查。

| 项目 | 复查结果与处理 |
| --- | --- |
| 弹窗和模板 | 使用共享 Flutter 组件，Android、iOS、桌面和 Web 同步获得统一选择面板、长内容滚动、八种新增话术和空模板保护。 |
| Android 凭证 | 锁定的 file_picker 8.0.7 会在打开相册前查询 ACTION_PICK；应用和插件原清单没有对应图片查询声明，存在 Android 11+ 包可见性风险。已补齐 image/* 查询。是否影响具体机型尚未真机复现。 |
| iOS 凭证 | 上一轮已改为照片来源、补齐权限说明；所有平台选图期间自动上锁后均可解锁继续添加。 |
| 桌面凭证 | 使用图片文件选择器；入口改为“选择图片”，避免暗示系统相册功能。 |
| Web 凭证 | 去除打开文件选择器前不必要的延时；保留读取流和 10 MB 上限。浏览器测试验证参数与读取处理，未自动操作系统文件窗口。 |
| 待处理清单导出 | Android/iOS 保留系统分享。Windows/macOS/Linux 改为另存为；Linux 的 share_plus 8 不支持文件分享。Web 原本调用临时目录和本地 File，已改为 Blob 下载。 |
| Web 其他导出 | file_picker 8.0.7 的 Web 实现没有 saveFile。公共保存路径改为浏览器下载，JSON 备份、Excel 和恢复前快照复用此修复。 |
| 版本显示 | Android/Windows 不受原来的不支持更新平台判断影响；iOS/Web/macOS/Linux 有相同风险。上一轮已分离版本读取与更新判断，本轮补齐平台矩阵测试。 |
| 关于与更新 | Web 的 Platform.isIOS 会抛异常，已替换。Web/macOS/Linux 以前会把不支持更新报成网络错误，现在显示平台说明，并且不请求更新服务。 |
| 提醒分享 | 取消分享不增加次数；部分平台无法返回确定结果，现在明确提示未计数，可使用复制入口。 |

### 历史验证证据

- Flutter 3.38.6 / Dart 3.10.7，依赖锁文件未升级。
- 全套 VM 单元与组件测试：296 项通过。
- Chrome 浏览器测试：16 项通过，包含实际生成 Blob、读取 Excel 内容、关于页、模拟图片读取和弹窗交互。
- Windows/macOS/Linux 平台分支测试：使用模拟保存窗口，实际写入并读取 Excel 文件，校验姓名、金额及取消行为。
- Android Manifest XML 解析及源码核对通过；图片选择与分享插件接口测试通过。
- Flutter 3.38.6 的 Windows Web 测试工具存在 URL 反斜杠问题；验证时在隔离 SDK 临时改为 URL 正斜杠，测试后已还原。未修改应用来绕过测试。

### 当时尚未完成的原生验证

- Android ARM64 调试构建已通过（2026-12-01 18:12），产物为 `build/app/outputs/flutter-apk/app-debug.apk`。安装到 Android 14 / LE2120 时手机锁屏，安装工具返回 -99，尚未确认真机启动；未操作手机中的业务数据。
- Windows 原生构建因 Flutter 引擎下载失败、文件占用未完成，未把平台分支测试称为原生窗口实测。
- iPhone/iPad、macOS、Linux 未进行真机运行。
- 本次没有发布新 APK/IPA，也没有验证 Android 发布包之间的覆盖升级；签名升级问题仍需用实际发布包另行验证。

### 当时的本机 Android 启动环境修复

- Android Studio 项目 SDK 已切回 Flutter 3.38.6 / Dart 3.10.7；`pubspec.lock` 未升级。
- 用户开启 Windows 开发者模式后，Dart 符号链接创建测试及 `pub get --enforce-lockfile` 通过。
- 补齐此前下载中断的 NDK 28.2.13676358；安装包 SHA-1 与 Google 官方仓库元数据一致。
- Maven 下载遇到 TLS 握手中断，使用本机已有代理 `127.0.0.1:7897`。Kotlin 编译器 2.1.0 的下载文件也已校验官方 SHA-1。
- C 盘 Pub 缓存与 D 盘项目触发 Kotlin 增量缓存的不同盘符异常。本机运行配置关闭 Kotlin 增量编译，并使用进程内编译、2 个 Gradle worker 和 2 GB 堆内存；随后的 APK 构建通过。
- 忽略目录 `.idea/runConfigurations/main_local.xml` 提供 `main.dart (local proxy)`，已在 IDE 中选中。此配置依赖本机代理处于运行状态，不作为项目的跨机器构建配置提交。
