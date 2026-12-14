# 双轨刷新连续动画

保留用户认可的红金双轨造型，改善过渡生硬和快速读取时看不到动画的问题。

## 改动

- 下拉达到阈值不再瞬间缩小轨道；加载从当前光点位置继续流动。
- 快请求直接进入成功状态时，也会执行完整的视觉收尾。
- 480ms 内连续滑行、双点汇合、轨道淡收、勾线描绘，完成后再用180ms淡出。
- 业务 Future 立即完成，数据立即显示，不为动画延迟读取或阻止下一次刷新。
- 新刷新使用独立 animationId，过期完成回调不能收起新一轮动画。
- 减少动画模式立即给出静态结果；离开页面停止绘制，销毁后不再通知。
- 慢请求中隐藏再返回时恢复加载反馈；已完成的旧反馈不会在返回时重播。
- 位移使用 Transform.translate，动画仅重绘指示器，不重建业务列表。

修改范围为 `app_refresh.dart`、`flow_refresh_indicator.dart`、拆出的
`flow_refresh_painter.dart` 和动画专项测试。未修改数据模型、版本号或保存流程。

## 验证证据

日志、截图和录像统一保存在 `build/flow-motion-20261206/`。

- `all-tests.log`：全量470项通过，含新增8项动画测试。
- `motion-targeted-tests.log`：26项定向复跑通过，不重复计数。
- 新增慢请求隐藏再返回用例后，`motion-final-tests.log` 27项复跑通过。
  独立用例累计471（全量470＋新增1），不重复累计复跑数量。
- 实际像素帧测试验证滑行、汇合、描勾存在连续变化，并验证加载到成功首帧无突变。
- 业务Future立即完成、新周期重入、首次直接success、隐藏、减少动画、销毁已覆盖。
- `analyze-delivery.log`：无error/warning，17条既有info。
- `home-motion-light.mp4`、`home-motion-dark.mp4`：第一轮安装包在真实模拟器上的刷新录制。
- `motion-state-contact-sheet.png`：模拟器分次手势采集的不同阶段，用于核对图形变化，
  不是单次刷新精确时序曲线。真实逐帧时序由专项像素测试验证。

最终 Android/Web/Windows 构建分别用时65.8/37.1/35.5秒且成功，见各 `build-*-final.log`。
`signing-final.log` 签名校验通过，模拟器 `adb install -r` 返回Success，启动Status: ok。
独立交付包 `gift-ledger-1.4.3-flow-motion.apk` SHA-256：
`AEAE0F7320AAA919AF8293A9EA276AFEC793C0B5D9319ACE725A3671B9A42216`。
`final-motion-dark.mp4` 是交付包复核录像，原记录及金额保持。
测试不增加数据库假延迟，不修改原有业务记录。
本轮尚未做iOS构建或实体Android设备验证；Windows/Web构建与设备视觉验收区分记录。
