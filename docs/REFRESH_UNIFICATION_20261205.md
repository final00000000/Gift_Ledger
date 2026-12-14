# 全局刷新统一与验证记录

> 历史阶段记录：本文中的 Material 圆盘方案已被用户否决；当前实现与验收以 FLOW_REFRESH_20261205.md 为准。
日期：2026-12-05。基于现有 1.4.3 功能及本地暗黑模式改动。
本次只调整数据列表的刷新交互和读取反馈，不改变记账业务规则。

## 用户反馈与根因

用户反馈首页刷新不好看、体验不佳，要求重新设计并全局统一。
源码审计发现以下问题：

- 首页旧胶囊按固定 120px 计算视觉进度，实际触发使用 Flutter 的视口比例判定；
  显示进度与触发时机不一致。胶囊固定在顶部，位置不跟随下拉距离。
- 首页同时使用文案、进度环、箭头、旋转图标和完成提示，其余页面使用默认圆环。
- 活动簿和待处理的空态位于刷新容器之外；短列表缺少始终可滚动的物理配置。
- 部分页面吞掉读取异常，或失败后用错误内容替换旧列表，反馈与真实结果不一致。
- 记录列表没有下拉入口，每次读取都会切换加载态并重播入场动画。
- 多标签和后台通知可能同时请求数据；旧结果或隐藏页面的错误提示会干扰当前页面。

## 资料检索与方案选择

本轮搜索并核对了 Flutter、Android 官方文档及自定义刷新库作者资料：

1. [Flutter RefreshIndicator](https://api.flutter.dev/flutter/material/RefreshIndicator-class.html)：
   复用框架手势、环形进度、松手触发和结束动画；短内容使用 AlwaysScrollableScrollPhysics。
2. [onRefresh](https://api.flutter.dev/flutter/material/RefreshIndicator/onRefresh.html) 与
   [edgeOffset](https://api.flutter.dev/flutter/material/RefreshIndicator/edgeOffset.html)：
   Future 应在真实操作结束后完成，边缘偏移用于避让遮挡。
3. [CupertinoSliverRefreshControl](https://api.flutter.dev/flutter/cupertino/CupertinoSliverRefreshControl-class.html)：
   刷新期间占据滚动内容空间，并依赖可越界的弹性滚动物理。
4. [Android Pull to refresh](https://developer.android.com/develop/ui/compose/components/pull-to-refresh)：
   刷新从内容顶部下拉触发，状态与指示器应协调，允许统一颜色和反馈。
5. [custom_refresh_indicator 作者仓库](https://github.com/gonuit/flutter-custom-refresh-indicator)：
   比较了自定义指示器及状态能力，本轮未引入该依赖。

采用官方 Material 控件封装为 `AppRefresh`。它适配当前混合使用的 ListView、
SingleChildScrollView 和 CustomScrollView；无需为统一视觉迁移全部页面到 Cupertino sliver。

## 统一交互与实现

| 项目 | 当前实现 |
| --- | --- |
| 外观 | 紧凑圆盘细环，背景取 AppColors.surface，环色取 AppColors.primary |
| 参数 | displacement 44、strokeWidth 2.5、elevation 1.5 |
| 触发 | 沿用框架 onEdge 默认行为，从列表顶部下拉；不另算视觉触发阈值 |
| 完成 | 等待实际 Future 完成后自然收起，无“已刷新”胶囊、无人为成功停留 |
| 失败 | 保留旧内容，统一显示“刷新失败，请重试”及重试动作 |
| 空／短内容 | AlwaysScrollableScrollPhysics + ClampingScrollPhysics，空态也在滚动容器内 |
| 状态 | 保留搜索、筛选、排序、当前标签和已显示数据；避免重播入场动画 |
| 辅助操作 | F5、读屏自定义刷新动作与触摸复用同一请求入口 |
| 减少动画 | 使用无旋转的静态刷新图标，保留框架触发流程 |
| 可见性 | isActive 与 TickerMode 控制反馈，隐藏标签不显示错误或执行旧重试 |

`displacement` 是指示器停靠距离，不是触发阈值。普通 AppBar 页面不重复增加安全区；
记录列表通过 edgeOffset 避让系统栏和展开的 SliverAppBar。
旧 `DashboardRefresh`、`DashboardRefreshPill` 已移除，所有入口使用同一组件。

页面的手动刷新通过 `throwOnError` 将失败交给 AppRefresh，后台／初次读取独立处理。
共用组件先保存 Completer 再执行读取，修复同步抛错后刷新请求永久占用的边界。
待处理两标签共用一次读取；读取期间发生写入通知时重新读取，避免展示过期快照。
首页、统计、联系人、活动簿及记录列表使用请求序号等现有机制阻止旧结果覆盖新状态。
记录详情展示抽到独立片段，记录列表主文件仍低于 800 行。

## 覆盖范围

| 数据页面 | 本次调整 |
| --- | --- |
| 首页 | 替换专属胶囊，保留原快照、空态与首次入场逻辑 |
| 统计 | 统一刷新，读取失败上抛，请求版本保护，保留筛选 |
| 联系人 | 失败保留已有名册，首次失败仍可显示重试 |
| 联系人详情 | 失败保留往来记录与档案 |
| 活动簿列表 | 空态、单条短列表均能刷新，旧内容不闪回加载态 |
| 活动簿详情 | 统一反馈，避免页面与刷新组件重复提示错误 |
| 待处理 | 未还／待收两个标签共用读取，空态可拉，共同失败只由可见标签提示 |
| 收礼／送礼／全部记录 | 新增刷新，保留搜索与筛选，只在首次读取成功后播放入场 |

新增／批量录入、名单编辑、核账、凭证编辑、备份恢复及设置不机械加入下拉手势。
核账重载会重建金额输入，凭证重载会覆盖未保存附件；这些操作继续沿用各自明确的操作入口。

## 本轮测试证据

所有路径以 `build/refresh-unification-20261205/` 为根目录，测试单例超时为 60 秒。

| 检查 | 结果 | 证据 |
| --- | --- | --- |
| 全量 Flutter VM 测试 | 453 项通过，约 28 秒 | all-tests.log |
| 刷新与待处理定向复跑 | 29 项通过，含新增跨标签共同失败用例 | refresh-final-tests.log |
| 隐藏页面与主导航复跑 | 14 项通过，含新增隐藏页错误用例 | navigation-refresh-tests.log |
| 刷新测试静态分析 | No issues found | refresh-tests-analyze-final.log |
| 应用及测试静态分析 | 无 error／warning，17 条 info | analyze-final.log |
| 第一轮 Android release | 构建成功，60.1 秒，67.0MB | build-apk.log |
| 最终 Android release | 构建成功，56.1 秒，67.0MB | build-apk-final.log |
| Web release | 构建成功，37.0 秒 | build-web.log |
| Windows release | 构建成功，38.0 秒 | build-windows.log |
| APK 签名 | 现有固定本地证书校验通过 | signing.log |

独立用例计数为 **455 = 全量 453 + 新增跨标签 1 + 新增隐藏页 1**。
29／14 项复跑与全量存在重叠，不再次累计；此前暗黑任务的 441 项也不额外相加。

测试覆盖小幅下拉取消、松手后单次请求、慢请求与重入、同步异常、失败重试、页面离开、
减少动画、F5、深浅色大字体、空态与短列表、搜索保留、旧元素保留及跨标签失败反馈。

## 模拟器检查与交付边界

第一轮包已保留数据覆盖安装到 Android 16 模拟器；以下文件记录实际操作：

- `home-dark.mp4`、`records-dark.mp4`、`events-dark.mp4`、`pending-dark.mp4`。
- 同名前缀的 `*-pulling.png`、`*-armed.png`、`*-after.png`，对应拖动与收起过程。
- `home-before.png`、`home-after.png`：刷新前后原记录保持，未新增或删除业务数据。

录像覆盖首页、记录列表、活动簿短列表和待处理，统一圆盘显示且内容未闪回整页加载。
文件名 armed 是采集时间点标签，不作为内部状态精确断言；触发语义由自动测试核对。

最终 APK 签名校验通过，并使用 `adb install -r` 保留数据覆盖安装成功。
文件 SHA-256：`2B6C015413F9A5FE82E4E69341D45C4914B2DF2FCC775712A111FADE75ABFC35`。
`final-home-dark.mp4`、`final-home-light.mp4` 及对应截图记录交付包的深浅色刷新，
圆盘随拖动显现，完成后收起，原记录与金额保持。测试未新增或删除业务记录。
本轮 Web／Windows release 构建通过，未将构建成功表述为本轮设备交互验收。
实体 Android 与 iOS 未在本轮运行。此文只记录已留证范围，不代表所有平台逐页设备验收。
