# 全局双轨流光刷新验收

用户明确不接受原生圆环和文字胶囊。本轮完整替换刷新视觉与手势驱动，保留上一阶段统一的8类数据页面、失败重试及旧数据保护。

## 当前设计

- 112×36逻辑像素的无容器双轨，红金节点沿交错流线运动，没有白底圆盘、默认圆环或文字胶囊。
- 下拉时轨道随拖动展开并下移；视觉进度与释放触发共用96逻辑像素距离，不依赖屏幕高度。
- 达到阈值后轻触觉反馈一次，回拉到阈值内取消待刷新；中段滚动、横向手势、系统取消不会误触发。
- 松手进入加载，节点1100ms一周流动；完成后勾线短暂收束退场。业务Future不等待装饰收尾，可以立即再次刷新。
- 失败保留旧内容并提供重试；隐藏标签不显示跨页错误。减少动画时静态反馈，不影响请求。
- 绘制只更新CustomPainter；拖动只更新指示器区域，保留列表Element和页面状态。

## 实现

- `lib/widgets/app_refresh.dart`：ScrollNotification状态机、固定触发距离、请求锁、语义/F5与错误反馈。
- `lib/widgets/refresh/flow_refresh_indicator.dart`：自绘轨道、节点、完成勾线、主题及减少动画。
- 首页、统计、联系人、往来档案、活动簿、活动详情、待处理双标签、记录列表共用AppRefresh。
- 本轮未新增依赖，未修改数据模型、业务数据、版本号或远程分支；stash仍保留。

## 资料比较

研究通过搜索并读取作者仓库完成，比较了以下现成方案：

- [custom_refresh_indicator作者示例](https://github.com/gonuit/flutter-custom-refresh-indicator)：飞机、空间穿梭、冰淇淋及任意CustomPainter指示器。
- [EasyRefresh作者仓库](https://github.com/xuelongqy/flutter_easy_refresh)：弹球、Bezier、波浪等多种Header。
- [Flutter ScrollNotification](https://api.flutter.dev/flutter/widgets/ScrollNotification-class.html)：滚动开始、更新、越界与结束通知。

最终选择为本项目自绘红金双轨，保留成熟的数据加载边界，避免引入与当前SDK不匹配的新依赖。

## 本轮验证

证据目录：`build/flow-refresh-20261205/`。

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| 全量Flutter VM | 462项通过，包含新增7项手势回归 | all-tests.log |
| 刷新定向 | 35项通过，属于全量子集不重复累计 | refresh-targeted-tests.log |
| 静态分析 | 无错误/警告，17条既有提示 | analyze-final.log |
| Android release | 构建成功60.9秒，签名校验通过，保留数据覆盖安装Success | build-apk.log / signing.log |
| Web release | 构建成功36.9秒 | build-web.log |
| Windows release | 构建成功40.0秒 | build-windows.log |

APK：`build/app/outputs/flutter-apk/app-release.apk`。
SHA-256：`944EDBFF867CF3CF8BA499710BB82AEDA377D8872D5374B7AB24BC57CE510587`。

模拟器实际录制了 `home-light.mp4`、`home-dark.mp4`、`records-dark.mp4`，同时保留pulling/armed/after截图。
主代理已检查深浅色首页与记录页：新双轨显示、完成收起、原3条记录及金额不变。
录像使用真实本地数据库，不增加假等待；请求较快时不强制播放完整加载周期。
慢请求的持续动画与状态保持使用测试中的可控Future验证，不能把展示时长当作真实请求耗时。

iOS本轮未构建；Web/Windows本轮只构建，未将构建视为逐页设备验收。未提交或推送。
