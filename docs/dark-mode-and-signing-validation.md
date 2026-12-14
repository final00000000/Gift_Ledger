# 暗黑模式与 Android 签名适配验收记录

> 本文记录本次需求、覆盖范围和验证依据。
> 当前状态：主题专项、既有回归和截图捕获已通过；Web 真实浏览器主题切换已验证。
> Android、Web、Windows 最终 release 构建及静态分析均以退出码 0 完成。
> 本次产物为本地验证版本，未提交、推送或发版。
> 设备验证、平台构建和截图检查分别记录，不能互相替代。

## 目标与边界

- 所有现有界面支持浅色、深色、跟随系统三种模式，默认跟随系统。
- 在设置页选择主题后即时生效，保存选择并在重新启动时恢复。
- 系统主题变化只影响“跟随系统”模式；手动选择具有优先级。
- 切换主题不丢失输入内容、路由、页面状态或业务数据。
- 用户已授权由实现者决定暗黑色值，无需逐项询问配色。
- 覆盖仓库现有 Android、iOS、Windows、Web 工程及对应平台外壳。
- Android 构建使用稳定签名来源，避免不同构建环境产生不同签名。
- 用户允许自建 keystore；应先查明是否存在可延续的旧签名密钥。
- 本次不包含 Git 提交、分支操作、推送或公开发布。
- 不卸载现有应用，不删除用户数据，不通过清空数据规避签名问题。
- 不新增仓库中不存在的 macOS/Linux 平台工程。

## 设计约束

保留现有红金品牌风格。深色使用暖墨色页面背景、分层卡片、暖灰正文及高对比强调色。
背景、表面、边框、正文、辅助文字、错误、成功、选中态应使用语义化颜色。
深色品牌按钮上的白色文字、图片原色等有意固定颜色不能机械替换。

本次需要同时覆盖原有 `AppTheme` 和新礼簿页面的 `LedgerColors` 两套颜色入口。
不使用全局反色或滤镜作为页面适配方案。共享组件优先复用主题约束，避免页面各自维护色值。

切换主题时还需检查对话框、底部面板、浮层、图表、输入框和原生系统栏。
普通正文、辅助信息、输入提示和错误提示应能在对应背景上清晰辨认。

## 页面覆盖矩阵

下列 17 个 Screen 和 1 个独立页面均需检查浅色、深色及主题切换。
下表“主题冒烟通过”仅表示双主题、390/1280 宽度无布局异常且页面底色继承当前主题；
不表示每种业务状态均已在真机逐项点击。证据见 `build/theme-tests.log`（66 个专项用例）。
截图路径以 `build/dark-mode-visual/` 为根目录。

| 页面 | 关键内容与状态 | 状态与证据 |
| --- | --- | --- |
| `DashboardScreen` | 顶部标题、余额 Hero、快捷入口、最近记录、空态、FAB、记录操作面板 | 主题冒烟通过；`legacy/{light,dark}/dashboard.png`；深色截图已人工查看 |
| `StatisticsScreen` | 总览、日期/类型筛选、图表、图例、无数据、隐私金额 | 主题冒烟通过；`legacy/{light,dark}/statistics.png` |
| `SettingsScreen` | 所有设置项、三种主题选择、安全模式、PIN 设置/修改/验证 | 主题冒烟通过；三模式截图；深色截图与真实浏览器交互已查看 |
| `RecordListScreen` | 收入/支出/全部、搜索筛选、摘要、时间线、滑动动作、删除确认 | 主题冒烟通过；`legacy/{light,dark}/record-list.png` |
| `AddRecordScreen` | 收/支/待办、新增/编辑、输入校验、数字键盘、日期、联系人匹配、保存确认 | 主题冒烟通过；`legacy/{light,dark}/add-record.png` |
| `BatchAddScreen` | 批量输入、日期和类型选择、返回图标、行列表、提交进度与错误 | 主题冒烟通过；含录入数据的双主题截图 |
| `PendingListScreen` | 待办卡片、筛选菜单、完成/编辑面板、完成/删除确认、空态 | 主题冒烟通过；`legacy/{light,dark}/pending-list.png` |
| `EventBookListScreen` | 活动簿卡片、创建/编辑面板、日期、删除确认、空态 | 主题冒烟通过；业务回归见 `regression-ledger.log` |
| `EventBookDetailScreen` | 活动头部、记录、汇总、操作面板、编辑与删除确认 | 主题冒烟通过；`ledger/{light,dark}/event-book-*.png` |
| `EventReconciliationScreen` | 渠道核账、差异、未分类、封账/重新开启、输入面板与确认 | 主题冒烟通过；`ledger/{light,dark}/reconciliation-*.png` |
| `ContactsScreen` | 搜索、列表、空态、新建/编辑联系人 | 主题冒烟通过；`ledger/{light,dark}/contacts-*.png` |
| `ContactDetailScreen` | 档案、汇总、往来记录、受保护信息 | 主题冒烟通过；`ledger/{light,dark}/contact-detail-*.png` |
| `PasteImportScreen` | 原文、默认值、解析预览、需处理过滤、行编辑、联系人选择、提交 | 主题冒烟通过；输入/预览双主题三尺寸截图；深色截图已人工查看 |
| `RecordAttachmentsScreen` | 加载/重试/空态、图片格、损坏/隐藏图片、预览、移除/放弃确认、保存 | 主题冒烟通过；空/有凭证双主题三尺寸截图；业务回归通过 |
| `BackupRestoreScreen` | 导出、备份摘要、文件预览、冲突/错误、恢复流程和按钮 | 主题冒烟通过；空/预览/成功双主题三尺寸截图；业务回归通过 |
| `TemplateSettingsScreen` | 列表、输入、添加/编辑、删除、恢复默认、空态与禁用态 | 主题冒烟通过；`legacy/{light,dark}/template-settings.png` |
| `AboutAppScreen` | 版本、更新状态、渠道、发行说明、链接和关于信息 | 主题冒烟通过；`legacy/{light,dark}/about-app.png`；更新回归通过 |
| `ContactMergePage` | 来源/目标联系人、冲突比较、合并总结、动作与隐私态 | 主题冒烟通过；联系人合并业务回归通过 |

## 共享组件覆盖矩阵

| 组件组 | 核对内容 | 状态与证据 |
| --- | --- | --- |
| 导航与布局 | Dock、AppBar、返回按钮、页面背景、滚动条、宽屏布局 | 双主题页面冒烟通过；系统栏/原生窗口调用契约测试通过；原生外观需设备验证 |
| 提示与浮层 | Toast、SnackBar、Tooltip、菜单、AlertDialog、BottomSheet | 7 类弹层双主题测试通过；联系人打开中切换回归通过；非全浮层逐项人工验收 |
| 隐私与安全 | PIN 输入、错误提示、PrivacyGuard、遮蔽文本、隐藏凭证 | PIN 双主题测试及 20 个既有隐私回归通过 |
| 日期与输入 | 农历日期、年月选择、今天/选中/禁用态、数字键盘、光标、选区、占位和校验 | 农历/数字键盘双主题测试通过；主题切换保留路由和输入测试通过 |
| 数据可视化 | 图表标签、网格、柱条、图例、轨道图、金额正负语义 | 统计页双主题冒烟和截图已生成；现有统计回归通过；未逐图人工查看 |
| 加载与异常 | 骨架屏、加载指示器、空态、错误、重试、禁用按钮 | 相关既有回归通过，备份/凭证空态截图已生成；不代表全状态人工验证 |
| 导入导出 | 文件操作面板、导出选项、导入确认和结果 | 导入/导出弹层双主题测试通过；粘贴与备份业务回归通过 |
| 更新流程 | 提示弹窗、渠道、发行说明、下载进度、安装、失败和重试 | 弹窗双主题测试及 92 个更新回归通过；未进行实际设备更新安装 |
| 图片与凭证 | 缩略图、原图预览、透明图背景、损坏占位、移除按钮 | 凭证页面双主题三尺寸截图已生成；相关业务/隐私回归通过 |

## 平台覆盖矩阵

| 平台 | 需要覆盖的项目 | 状态与证据 |
| --- | --- | --- |
| Android | API 23+ 状态栏/导航栏图标与背景；亮/暗资源；Android 12+ 系统启动页；自定义启动布局；系统主题变化 | 最终 universal release 构建及签名检查通过；无设备，未验证启动、系统栏或安装 |
| iOS | 动态启动背景与图片资源；运行状态栏；系统主题变化；不强制浅色界面 | XML 静态检查完成；无 Xcode，未构建或运行 |
| Windows | Flutter 内容；应用手动模式与标题栏一致；跟随系统模式响应系统变化；窗口启动背景 | 最终 release 构建通过，隐藏启动后进程存活且响应；未人工核验标题栏外观 |
| Web | 首屏背景、`color-scheme`、浏览器主题色；系统偏好变化；持久化选择；宽窄屏 | 最终 release 构建通过；真实浏览器主题联动、刷新恢复通过；最终 bundle 无页面/控制台错误 |
| macOS / Linux | 仓库未提供平台工程 | 不适用，不声称已适配 |

初次检查的固定浅色入口已纳入本次修改范围，原始风险如下（不表示当前代码仍未修改）：

- `main.dart` 仅配置浅色主题，启动系统栏和底部 Dock 使用固定浅色。
- `LedgerColors` 使用静态浅色值，`LedgerSurface` 的默认表面色同样固定。
- Android 暗色启动主题仍引用白底图片，Android 12+ 暗色启动背景仍为白色。
- iOS LaunchScreen 背景固定白色。
- Windows 标题栏目前仅读取系统偏好，没有应用手动主题选择的同步入口。
- Web 入口没有暗色启动背景与配色声明。

## Android 签名验收

稳定的 keystore 能保证后续构建沿用相同身份，不能使一个全新签名自动匹配已安装旧包。
能否覆盖现有安装，必须比较旧包与新包的证书，并检查包名、版本等安装条件。
若旧签名私钥不可获得，应明确记录兼容边界，不能声称新 keystore 已解决旧包覆盖安装。

| 项目 | 验收要求 | 状态与证据 |
| --- | --- | --- |
| 现状调查 | 识别本地/CI 签名来源与 release 是否回退 debug 签名 | 已修正 release 固定签名及失败策略；见 `BUILD.md` |
| 旧包身份 | 记录可获得旧 APK 的包名、版本、签名证书 SHA-256 | 本地 v1.0.1/v1.2.7/v1.3.1 同证书；公开 v1.4.0 不同，见审计 JSON |
| 密钥延续 | 优先使用匹配旧 APK 的可用私钥；无法延续时说明原因 | 保留本地旧证书，导入独立 keystore；公开 v1.4.0 旧私钥未找到 |
| 密钥保护 | keystore、密码不进入版本库或日志；保存位置与备份说明明确 | 密钥与本地配置设为忽略；备份说明见 `BUILD.md`；未执行提交或上传 |
| 构建一致性 | 本地与 CI 采用同一配置契约；正式包缺少签名时明确失败 | Gradle signing report/dry-run、错误别名及缺失密钥拒绝验证通过；远端 Secrets 未配置 |
| 新包签名 | 构建 APK 并验证证书；重复构建不改变签名身份 | 导入密钥重签验证通过；证书校验器 4 项测试通过；最终 APK 签名检查通过，匹配保留证书 |
| 覆盖安装 | 有兼容旧包和设备时执行保留数据覆盖安装；否则说明验证限制 | 无 Android 设备，未执行；公开 v1.4.0 与保留证书不兼容 |

本文只允许记录证书指纹、别名、路径及配置方式，不记录密码、私钥或 keystore 内容。
具体签名配置及操作说明由 `BUILD.md` 维护。

审计证据为 `build/signing-audit/report.json`：保留证书 SHA-256 为
`2060236ab8d75eb540c1dda7a66c0fbf7409a2acde1652020c4c834c2e5a17bf`，公开 v1.4.0 为
`f399fae8373f600546d581e100fee73f0fb92b8ce81670ae2329c2cb2d032d22`。
因此本次修复能稳定后续签名，并保留匹配本地旧证书的升级身份，不能解决公开 v1.4.0 的既有签名冲突。

## 自动验证计划

1. 设置持久化：无值/非法值回退跟随系统，三种选择保存与重新加载，保存失败处理。
2. 主题行为：系统亮→暗→亮；手动模式不随系统改变；重新选择跟随系统后恢复联动。
3. 页面渲染：覆盖上表全部页面及高风险弹窗，在双主题下检查异常和关键颜色。
4. 状态保留：主题切换前后保留表单输入、当前导航与业务数据。
5. 颜色扫描：检查 `AppTheme`、`LedgerColors`、固定白/黑色及直接十六进制颜色；逐项判断有意例外。
6. 质量检查：格式检查、`flutter analyze`、相关测试与现有回归测试。
7. 构建验证：使用本机实际可用工具链构建 Android、Web、Windows；iOS 需 macOS/Xcode 环境。
8. 运行复核：启动可运行平台，检查浅/深主题、移动尺寸/宽屏、系统栏与关键弹窗，保留截图。

测试应使用合理超时，单项测试超时上限按项目要求设为 60 秒；长构建应保留日志并持续检查状态。
不得将代码扫描、编译成功或 Widget 测试等同于全平台真机验证。

## 验证结果记录

结果区分测试、截图捕获、人工查看及真实平台运行；命令未留存完整参数时仅记录已确认范围。

| 验证项 | 命令/场景 | 结果 | 证据 |
| --- | --- | --- | --- |
| Dart 格式 | `dart format --output=none --set-exit-if-changed`；覆盖 main、theme/screens/widgets、ConfigService、UpdateRepository、主题测试及两项新增 ledger 文件 | 109 个文件，0 changed，退出码 0 | `build/dark-mode-format.log` |
| 静态分析 | 最终 `flutter analyze --no-fatal-infos` | 退出码 0；16 项既有 info，无 warning/error | `build/dark-mode-analyze-final.log` |
| 主题与设置专项测试 | `flutter test test/theme` | 66 项通过 | `build/theme-tests.log` |
| 既有回归测试 | root / ledger / update / privacy 四组 | 54 / 104 / 92 / 20 项通过，共 270 项 | `build/regression-{root,ledger,update,privacy}.log` |
| 联系人弹层主题切换 | `test/ledger/ledger_modal_theme_transition_test.dart` | 打开中切换背景与输入同步，1 项通过 | `build/regression-ledger-modal.log` |
| 最终核心/更新/主题复跑 | core + update + theme 合跑 | 162 项通过；属于上述用例复跑，不重复累计 | `build/regression-final-core-update.log` |
| Web 外观脚本 | `node --test tool/test_web_appearance.cjs` | 4 项通过 | 执行输出；脚本位于 `tool/` |
| Python 工具回归 | `tool/test_*.py` | 16 项通过，包含签名校验器测试 | 执行输出；测试位于 `tool/` |
| 页面与弹层双主题检查 | 18 页双主题双宽度；农历/PIN/键盘/联系人/导出/导入/更新弹层 | 纳入 66 项主题专项并通过；不代表所有业务分支真机验证 | `test/theme/theme_screens_test.dart`、`theme_dialogs_test.dart` |
| Android 构建 | 最终 universal APK release | 退出码 0，签名校验通过 | `build/dark-mode-apk-final.log`、`build/app/outputs/flutter-apk/app-release.apk` |
| Android 证书对比 | 本地历史 APK、公开 v1.4.0、导入密钥重签及 Gradle 失败路径 | 本地历史证书一致；公开 v1.4.0 不兼容；CI Secrets 未配置 | `build/signing-audit/report.json` |
| Android 覆盖安装 | 保留数据升级安装 | 未运行：无设备 | 审计 JSON 的 `deviceInstallTested=false` |
| Windows 构建及启动 | 最终 Windows release；隐藏启动 | 构建退出码 0；观察时 PID 25740、`Responding=True`、`HasExited=False`；非标题栏截图验证 | `build/dark-mode-windows-final.log`、进程检查输出 |
| Web 构建及启动 | 最终 Web release，真实浏览器设置交互与刷新 | 构建退出码 0；修复启动插件/UA 问题并清理本测试源旧 service worker 缓存后重载，`pageerrors=[]`、`consoleerrors=[]` | `build/dark-mode-web-final.log`、浏览器检查输出、`build/dark-mode-visual/web-settings-dark.png` |
| iOS 构建/静态检查 | XML 静态检查 | 静态检查完成；无 Xcode，未构建运行 | 平台资源检查记录 |
| 账本截图捕获 | `test/ledger/visual_capture.dart`，light/dark 各 3 用例 | 11 状态 × 3 尺寸 × 2 主题，共 66 张；捕获用例通过 | `build/visual-ledger-{light,dark}.log`、`build/dark-mode-visual/ledger/` |
| 原有页面截图捕获 | `test/theme/legacy_visual_capture.dart` | 19 用例通过，19 张截图 | `build/visual-legacy.log`、`build/dark-mode-visual/legacy/` |

计数口径：337 个 Flutter 用例按分组通过（66 + 270 + 1）；最终 162 项复跑不再次计入。
另有 25 个截图用例（6 个账本、19 个原有页面）生成 85 张 PNG，加上真实 Web 截图共 86 张。
Node 4 项、Python 16 项工具测试单独统计，不加入 Flutter 用例数。

真实 Web 浏览器已观察到：设置选择深色立即生效；手动深色不随系统浅色改变；选择跟随系统后
响应系统深色→浅色；保存深色后刷新仍为深色。最终 bundle 在清理本测试源旧 service worker 缓存后
重新完成三模式交互验证，Web 截图也已更新为最终版。主代理已人工查看首页、设置及导入的深色截图。

截图捕获曾发现预览首页入场动画未启动，现已修正并重新截图；捕获测试增加动画完成断言。
其余截图的生成不等同于逐张人工审阅。账本 320 宽截图使用 1.5 倍字体，390/1280 宽使用 1 倍字体。

## 本地验证产物

以下是当前工作区的最终构建输出，未作为新版本发布。Windows 应与同目录的 DLL 和 `data/` 一起使用；
Web 目录需要通过 HTTP 服务提供，不能只双击入口 HTML 视为部署验证。

- [Android universal APK](D:/Desktop/MyProject/Android/Gift_Ledger/build/app/outputs/flutter-apk/app-release.apk)
- [Windows 可执行文件](D:/Desktop/MyProject/Android/Gift_Ledger/build/windows/x64/runner/Release/Gift_Ledger.exe)
- [Windows 完整运行目录](D:/Desktop/MyProject/Android/Gift_Ledger/build/windows/x64/runner/Release)
- [Web 构建目录](D:/Desktop/MyProject/Android/Gift_Ledger/build/web)
- [Web 深色设置截图](D:/Desktop/MyProject/Android/Gift_Ledger/build/dark-mode-visual/web-settings-dark.png)

首页列表与刷新调整后的 APK 文件 SHA-256：
`2BF572D8B4F1DDA15B57E2E51BD843E8123E0AE596A50E0D12AB4D42DDC26F8C`。
其签名证书通过 `tool/verify_android_signing.py` 检查，与上文保留证书一致。

## 交付判断

当前结论：**已验证范围内通过，最终构建、分析和回归已完成；不等同于全平台设备验收成功。**

剩余边界：Android 已完成下述模拟器验证，尚未进行实体设备验证；iOS 无 Xcode，未构建运行；Windows
仅验证了隐藏启动后的进程响应，未人工核验标题栏；公开 v1.4.0 的旧签名不兼容且旧私钥未找到；
远端 CI Secrets 未配置。
以上事项不能因新 keystore、构建通过或截图通过而自动判定解决。本次未卸载应用或删除用户数据。

## 主题选择器显示修正与模拟器验证

本节更新前述 Android 未安装的阶段性状态。此前 `ChoiceChip` 的勾号与模式图标重叠，
外观卡片在左对齐的父布局中随内容收缩。现改为全宽卡片、三个等宽模式选项，
模式图标与右上角选中标记独立布局；内部宽度不超过 320 或字号至少 1.5 倍时改为纵向列表。
沿用原有主题控制器、持久化及失败回滚，复用单个选项组件处理两种布局。

- 定向布局与主题行为测试 19 项通过，含满宽、等宽、不重叠、大字号、键盘、单选语义和保存状态。
  日志：`build/theme-selector-tests.log`。
- 两个组件与相关测试静态分析通过；APK release 构建成功，日志：`build/theme-selector-apk.log`。
- 已发现并启动 SDK 独立目录中的 Pixel 9 Pro XL（Android 16，`emulator-5554`）；
  使用 `adb install -r` 覆盖安装成功，保留已有记录，应用启动成功。
- 在模拟器设置页实际切换深色，检查卡片对齐、模式选中状态与系统栏明暗，崩溃缓冲区无记录。
  截图：`build/theme-selector-light.png`、`build/theme-selector-dark.png`。
- 本轮仅重新构建 Android APK；此前 Windows/Web 产物不包含本次选择器布局调整。

## 首页列表与刷新反馈调整

- 深色时间线卡片与时间点移除红／金扩散阴影，改用中性细边框和表面底色；
  金额、类型及实心时间点保留收送颜色，浅色列表保留原样。
- 首页复用框架下拉触发与防重入逻辑，只自定义顶部反馈：下拉进度、松开刷新、
  旋转加载、成功勾号与失败提示。提示收起不推动列表，不人为延长数据读取。
- 已有空态及有记录页面刷新时都保留原内容；加载失败不显示成功。请求序号避免
  过期读取结果覆盖新快照，减少动画设置下使用静态反馈。
- 刷新专项 14 项通过（`build/dashboard-refresh-tests.log`），相关主题、首页、
  时间线及隐私回归 92 项通过（`build/home-refresh-regression.log`）；修改文件静态分析无问题。
- 最终 APK 构建及固定证书校验通过（`build/home-refresh-apk-final.log`），已覆盖安装至
  Pixel 9 Pro XL / Android 16 模拟器并实际执行深浅主题下拉刷新，崩溃缓冲区无记录。
  深色截图为 `build/home-refresh-dark-pulling.png` 和 `build/home-refresh-dark-complete.png`，
  录屏为 `build/home-refresh-dark-demo.mp4`。本轮未重建 Windows/Web 产物。
