# Release Notes - v2.0.0

## 🎉 随礼记 v2.0.0

2026-12-19 发布 · stable 通道 · Build 2000099

## ✨ 新增与优化
- ⚡ Web 大账本在无筛选且不请求汇总时，分页直接推进 IndexedDB 游标，减少逐条处理。
- ⚡ Web 统计结果按账本修订号、月份和筛选条件复用，最多缓存 8 组，并复用相同的并发查询。
- ⚡ 备份预检复用已解析数据，仅在旧记录缺少稳定身份时计算兼容摘要，减少重复工作。
- ✨ 恢复预览显示 JSON 备份格式版本与旧记录身份补齐提示。
- ✨ Excel 支持按年份和礼簿组合筛选导出，空结果会提示调整条件。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v2.0.0-build2000099-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v2.0.0-build2000099-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v2.0.0-build2000099-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v2.0.0-build2000099-unsigned.ipa`

## 💾 升级与安装

- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。
- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，升级时需先完成备份，再卸载旧版并安装新包。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。

## ✅ 验证

- 全套 Flutter VM 单元与组件测试 553 项通过，其中包含备份恢复、迁移、Web 存储、统计、导出和 Windows 导出分支回归；22 项 Python 发布工具测试通过。
- Android API 36 模拟器从 v1.5.3 覆盖升级到 v2.0.0，虚构测试记录保留，应用成功启动。
- Windows Release 与 Web Release 构建通过。Windows 隔离空账本启动冒烟成功并完成数据预热，未访问本机已有账本，本轮未做交互式界面验收。
- Web 浏览器直接调用生产 IndexedDB 存储实现，验证 50,000 条虚构记录的分页、筛选和汇总。Flutter Chrome 测试运行器未能启动测试。
- `flutter analyze --no-pub` 报告 13 条 info、零 warning 和 error。命令因 info 返回退出码 1。
- iOS 本轮未测试。正式 iOS 产物由发布工作流构建。
