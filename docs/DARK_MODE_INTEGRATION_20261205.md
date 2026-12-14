# 暗黑模式整合与验收记录（2026-12-05）

本轮以 `master` 的 `29db752`（1.4.3）为功能基线，恢复并整合本地
`stash@{0}`（`0c9a68a`）的主题实现，补入远程暗黑分支 `c1543fe` 的新增组件适配。
原 stash 保留，未提交、推送或发布新版本。

本文记录本轮证据，不替代或改写历史文件
`docs/dark-mode-and-signing-validation.md`。日志与截图统一放在
`build/theme-integration-20261205/`；下文日志名均相对此目录。

## 目标与保留行为

- 支持浅色、深色、跟随系统，默认跟随系统；保存后可恢复，保存失败回滚并反馈。
- 切换主题保留当前路由、表单输入、回礼选择、查重决定及逐行收付款渠道。
- 保留 1.4.3 的回礼关联、录入查重、逐行渠道，以及保存前重验和批量事务保护。
- 保留新版统一弹窗、选择面板、提醒编辑器、移动相册、主导航按需挂载及刷新体验。
- Android 保留单 `MainActivity` 与 `BrandSplashOverlay` 开屏链路。
- 保留既有发布流程：各平台安装包上传草稿，附件齐全后公开 Release。
- 不删除应用数据，不以卸载、清空数据或修改签名身份代替兼容验证。

## 实现与本轮修复

`ThemeController` 统一管理模式与持久化，包括防重复保存、失败回滚和销毁后的通知保护。
`AppColors` 通过 `ThemeExtension` 提供语义色，礼簿组件使用 `LedgerColors.of(context)`
读取当前主题。图片和品牌插画的固定颜色不作机械反色。

页面背景、正文、辅助文字、边框、输入、选中、禁用、错误、金额与系统栏分别使用对应语义。
按钮、输入和浮层继续沿用现有尺寸、圆角、关闭手势及隐私约束。

本轮验证发现并修复以下实际问题：

1. **查重决定丢失**：`showEntryReview` 原先在弹层重建时创建新 decisions Map。
   主题改变会清空已选择的“跳过”。现在在创建路由前保存同一 Map，弹层重建继续复用。
   320px／390px 回归均验证切换前后的决定与渠道合计。
2. **相册主题固定**：原相册把打开时的 `ThemeData` 作为快照传入插件。
   新增 picker／viewer delegate，在构建时读取当前路由主题，保持选择器、预览页、
   Provider、已选图片和当前预览位置；保留三列、分页和 10 MB 文件校验。
3. **系统栏样式覆盖**：Android 原生运行期和 Dart 帧后同步不再覆盖页面自身的状态栏样式。
   首帧前允许初始化，之后由当前路由的 `AnnotatedRegion` 决定图标明暗，
   避免深色模式下亮色标题栏出现低对比图标。
4. **相册生产入口灰屏**：设备初测暴露了插件泛型被推断为 `dynamic` 的接线问题。
   选择器与预览改用明确泛型的共用 factory，测试直接覆盖生产入口，包含权限结果、
   打开、取消和确认回传；修复后设备已完成选图、预览及主题切换。
5. **相册确认与勾选对比度**：修正插件确认文案及勾号前景色，使用当前主题的 `onSecondary`。
   浅／深色回归检查文案、勾号与选中底色的对比度达到 4.5:1，保留原确认回调。

本地原有的联系人弹层背景、记录详情强调色动态更新，以及输入保留测试一并保留。

## 覆盖矩阵

| 范围 | 实现与验证内容 | 本轮证据 |
| --- | --- | --- |
| 主题选择与状态 | 三模式、非法值回退、持久化、保存失败、重复操作、路由与草稿保持 | `core-theme-tests.log` |
| 原有页面 | 18 个页面入口的浅／深色、390px／1280px 布局和主题底色 | `test/theme/theme_screens_test.dart`，核心主题日志 |
| 原有浮层 | 农历、PIN、数字键盘、联系人、导入／导出、更新提示 | 核心主题日志；业务日志中的联系人弹层回归 |
| 1.4.3 录入功能 | 回礼选择、查重跳过／保留、渠道合计、逐行默认值与覆盖值 | `entry_theme_transition_test.dart`，核心主题与业务日志 |
| 新版共享组件 | 统一弹窗、选择器、提醒编辑器；320px、1.5 倍字体和输入保持 | `shared_surfaces_theme_test.dart`，核心主题日志 |
| 相册与预览 | 生产入口与预览路由、确认回传；切换时保留状态；确认与勾选对比度 | `gallery-production-tests.log`；模拟器截图 |
| 系统栏 | 根主题同步不覆盖当前路由按背景指定的图标亮度 | `system-ui-tests.log` |
| 隐私与业务 | 联系人、封账、关联、批量提交、凭证、恢复、隐私锁和更新 | `business-tests.log` |
| Android | 原生模式恢复、窗口／导航栏联动，保留新版单入口；最终包签名及覆盖安装 | APK 构建、签名日志；模拟器记录见下文 |
| Web | HTML 首屏、`color-scheme`、浏览器主题色、手动模式与系统模式联动 | release 构建及实际浏览器 9 个场景通过 |
| Windows | 应用手动模式与标题栏联动、恢复跟随系统 | release 构建通过，进程响应正常；标题栏未人工核验 |
| iOS | 动态启动色、原生窗口手动模式同步 | XML／资源静态检查；未构建运行 |

页面冒烟检查验证布局异常、主题亮度和页面底色，不代表所有业务分支或所有像素逐项验收。
相册 Widget 测试使用生产 factory、delegate 和插件 State，并模拟设备媒体响应；
生产入口回归与模拟器媒体库操作分别留证，不能互相替代。

## 自动测试结果

| 分组 | 通过数 | 日志 |
| --- | ---: | --- |
| ledger／privacy／update／widgets／attachments／模板与导出 | 271 | `business-tests.log` |
| 根目录核心测试与完整主题目录（当时包含的测试） | 161 | `core-theme-tests.log` |
| 路由系统栏优先级 | 1 | `system-ui-tests.log` |
| 相册动态主题与生产入口 | 8 | `gallery-production-tests.log` |
| **本轮 Flutter VM 合计** | **441** | 271 + 161 + 1 + 8，均有 `All tests passed!` |

相册 8 项包含原先的 2 项复跑和新增 6 项，`gallery-theme-tests.log` 的旧 2 项不再次累计。

新增主题测试覆盖回礼、查重、渠道、共享浮层、系统栏和相册。
测试使用 `flutter test --no-pub --timeout 60s`，分组串行执行；单项另有更短超时的仍保留。
初次查重失败保存在 `entry-theme-repro.log`，修复后的通过结果在 `core-theme-tests.log`。
初次 `theme-tests.log` 中的失败不能作为最终结果，也不重复计入通过数。

分组复查命令：

```powershell
flutter test --no-pub --timeout 60s "test/ledger" "test/privacy" "test/update" "test/widgets" "test/attachments" "test/services/template_service_test.dart" "test/services/export_share_test.dart" "test/services/pending_export_test.dart"
$rootTests = @(Get-ChildItem -LiteralPath "test" -Filter "*_test.dart" -File | ForEach-Object FullName)
flutter test --no-pub --timeout 60s @rootTests "test/theme"
flutter test --no-pub --timeout 60s "test/theme/system_ui_theme_test.dart"
flutter test --no-pub --timeout 60s "test/theme/gallery_theme_transition_test.dart" "test/theme/gallery_production_entry_test.dart"
```

首次核心主题组执行时，后补的系统栏与相册生产入口测试尚未全部存在。
现在运行完整 `test/theme` 会包含后补测试，不能再与两个定向命令的数量相加。

**浏览器专用 Flutter 测试未通过验收，不计入 441 项。** Chrome／Edge 的 Flutter 启动器未能建立
有效连接，独立 headless-shell 停留在首个测试载入。相关会话已停止，日志保留为
`browser-tests.log`、`browser-edge-tests.log`、`browser-headless-tests.log`。
这些失败日志不作为通过证据；实际 release 页面的浏览器验证见下节，未代替浏览器导出测试。

`tests-analyze.log` 记录新增录入／共享主题测试和测试宿主的定向分析无问题。
最终分析以 `analyze-delivery.log` 为准：无 error／warning，存在 17 项 info。
`format-all-changes.log` 记录 125 个文件格式检查、0 changed；`diff-check.log` 无输出且命令退出码为 0。
较早的 `analyze-lib-final.log` 不作为最终分析证据。

## Web 实际浏览器验证

使用当前 `build/web` release 在本地独立测试地址运行，验证 390px 和 1280px 宽度。
`web-validation.json` 与 `web-validation.log` 记录 `passed: true`，9 个场景全部通过：
初始系统浅色、手动深色、系统浅色下保持手动深色、刷新恢复深色、重新跟随系统浅色、
跟随系统深色、系统深色下手动浅色，以及宽屏浅／深色。

每个场景同时检查 Flutter 页面像素、HTML 背景、`color-scheme`、浏览器 `theme-color`
与保存值，`pageErrors`、`consoleErrors`、`requestFailures` 均为空。
相册仅经 IO 条件导入参与原生应用，最后相册修正不改变已验证的 Web 代码路径。

## 构建、签名与安装

| 产物 | 结果 | 证据 |
| --- | --- | --- |
| Android release APK | 交付构建成功，约 67.0 MB | `build-apk-delivery.log` |
| APK 签名 | 前一轮包证书校验成功；交付包签名复核通过 | `apk-signature-delivery.log` |
| Web release | 构建成功 | `build-web.log` |
| Windows release | 交付构建成功 | `build-windows-delivery.log` |
| iOS | 未构建，无本机 Xcode 环境 | 不计入构建通过 |

本轮构建命令：

```powershell
$env:ANDROID_HOME = "D:/AndroidSDK"
$env:ANDROID_SDK_ROOT = "D:/AndroidSDK"
flutter build apk --release --no-pub
python "tool/verify_android_signing.py" "build/app/outputs/flutter-apk/app-release.apk" --apksigner "D:/AndroidSDK/build-tools/36.0.0/apksigner.bat"
flutter build web --release --no-pub
flutter build windows --release --no-pub
```

上述环境值仅用于构建进程；没有改变全局系统配置。签名校验不等于可覆盖所有历史发行包。
本地证书与远程固定发布证书的差异及配置规则见 `BUILD.md`，没有修改远程 Secrets。

本轮前序 Android 包已使用 `adb install -r` 安装到 Pixel 9 Pro XL／Android 16 模拟器，
安装结果为 `Success`，启动入口为 `com.giftmoney.gift_ledger/.MainActivity`。
原有三条记录保留，证据包括最终安装后的 `final-home.png` 与 `final-record-list.png`。
相册确认对比度修复后的交付构建已成功（`build-apk-delivery.log`，62.5 秒），
签名复核通过（`apk-signature-delivery.log`），再次 `adb install -r` 返回 `Success`。
设备实际版本为 `1.4.3+1040399`，原三条记录及金额保持。交付 APK SHA-256：
`BD7EC2E37F38E812206CD5E80F38F8634F49AA2DB3B0583382AB0A2061B5E8A3`。
Windows 前序产物启动后 PID 33036 的 `Responding=True`，只证明进程响应正常。

首轮 APK 构建中出现 Kotlin 跨盘增量缓存诊断，编译回退后构建成功；最终构建亦成功。
未删除缓存或应用数据来规避该问题。最终产物位于：

- Android：`build/app/outputs/flutter-apk/app-release.apk`
- Web：`build/web/`
- Windows：`build/windows/x64/runner/Release/Gift_Ledger.exe`（运行时需同目录依赖）

## 模拟器操作记录

已保留以下实际交互截图与对应 UI XML：

- `settings-dark.png`、`settings-light.png`：应用手动深／浅色选择。
- `manual-light-system-dark.png`：系统切深色后，应用手动浅色仍保持。
- `follow-system-dark.png`、`follow-system-light.png`：跟随系统恢复动态亮暗切换。
- `record-detail-dark.png`、`record-detail-live-light.png`：详情保持打开时，背景、文字和强调色更新。
- `final-home.png`、`final-record-list.png`、`final-record-detail.png`：阶段 APK 的原记录和页面。
- `final-attachments.png`、`final-picker-menu.png`：阶段 APK 的凭证入口与选择面板。
- `verified-gallery-light.png`、`verified-gallery-dark.png`、`verified-gallery-selected.png`：
  生产相册入口修复后实际显示、亮暗变化和选中照片。
- `verified-preview-dark.png`、`verified-preview-live-light.png`、`verified-gallery-back.png`：
  选图进入预览、打开中切换系统亮暗、返回相册后保留选择。
- `verified-list-landscape.png`、`verified-list-portrait.png`：记录页旋转后系统栏图标正常。
- `verified-batch-dark.png`、`verified-channel-dark.png`、`verified-channel-live-light.png`、
  `verified-batch-channel.png`：连续录入逐行渠道与打开中的主题变化；未保存测试数据。

前四组属于本轮第一轮 APK 的实际操作；`final-*` 是后续阶段截图，不因文件名包含 final
就视为交付包证据。`verified-*` 已验证生产相册、预览、返回选择、系统栏旋转和逐行渠道。
最后确认按钮对比度修正已通过 8 项相册回归，交付包也已重装并完成实际复核：

- `delivery-gallery-selected-light.png`、`delivery-gallery-selected-dark.png`：选中照片保持，
  确认文案与选中勾号在浅／深色背景清楚可辨。
- `delivery-preview-dark.png`、`delivery-preview-light.png`：预览保持当前照片、选择状态，
  系统亮暗变化后标题栏与确认区域同步更新；返回仍有一张选中照片。
- `delivery-gallery-cancel.png`：取消后凭证仍为 0／6，未向原记录保存测试图片。
- `delivery-manual-dark.png`、`delivery-restart-dark.png`：系统保持浅色时手动选择深色，
  强制停止后重新启动仍为深色，原有记录保持。
- 最终启动进程日志 `device-logcat-delivery.log` 未检出 Flutter 异常栈或 FATAL EXCEPTION。
  模拟器系统亮暗和旋转设置已恢复测试前状态，应用保留用户原有手动深色选择。

## 维护与验证边界

- iOS 仅完成资源／XML 静态检查，未构建、未运行；实体 Android 设备尚未验证。
- Android 12+ 系统启动屏首先按系统资源配置取色，Activity 启动后恢复应用手动选择。
  不保证进程启动前的系统开屏已读取应用偏好。
- Windows 进程响应正常，但 computer-use helper 缺失，未人工核验标题栏外观；
  Web 9 个实际主题场景通过不代表浏览器导出测试通过。
- 测试与构建使用本轮新证据，历史主题测试、历史截图不累计到本轮 441 项。
- 恢复的部分页面超过 500 行警戒线：新增记录 748、批量录入约 717、记录列表 777、首页 733；
  统一选择面板 612 行，均低于 800 行硬限制。可后续提取详情面板、录入协调与选项呈现，
  本轮避免为了缩短文件而扩大业务迁移范围。
- 原有发布工作流约 578 行、核心流程测试约 546 行；本轮没有将其扩展成新职责。
- 本次结论：441 项 VM 回归、三平台 release 构建及 Web 9 个实际场景通过，
  Android 最终交付包签名、覆盖安装、相册／预览动态主题及重启恢复验证通过。
  其余设备与平台边界按上述记录保留，不把局部验证表述为全平台真机验收。
