# Release Notes - v1.5.0

## 🎉 随礼记 v1.5.0

2026-12-14 发布 · stable 通道 · Build 1050099

本次版本聚焦主题体验、刷新反馈和大账本统计路径，同时收紧发布签名校验。

## ✨ 新增与优化

- 🎨 **三种主题模式**。支持浅色、深色和跟随系统，页面、弹层、相册预览与 Android、iOS、Windows、Web 外壳同步更新；切换时保留表单输入、回礼关联、查重决定和逐行渠道。
- ✨ **红金双轨刷新**。首页、统计、联系人、活动簿、待处理和记录列表统一下拉阈值、流光动画、完成勾线、失败保留和重试体验；减少动画时使用静态反馈。
- ⚡ **统计与 Web 存储优化**。统计页优先使用聚合查询，隐藏标签页暂停全量刷新，Web IndexedDB 访问按职责拆分，减少重复解码和无效刷新。
- 🔐 **发布签名保护**。本地构建优先读取独立签名仓库，CI 使用固定 secrets，并在构建前后校验证书指纹。

## 🐛 修复

- 修复主题切换期间页面状态和业务选择丢失。
- 修复旧异步结果覆盖新快照、隐藏页面错误干扰当前页面和刷新整页闪烁。
- 补充统计、导入导出、安全解锁、刷新和主题回归测试。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v1.5.0-build1050099-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v1.5.0-build1050099-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v1.5.0-build1050099-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v1.5.0-build1050099-unsigned.ipa`

## 💾 升级与安装

- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。
- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，升级时需先完成备份，再卸载旧版并安装新包。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。

## ✅ 验证

主题、刷新、统计、导入导出和安全解锁定向回归共 157 项通过。`flutter analyze --no-pub` 无 error / warning，保留 13 条 info 提示。Chrome / Edge Flutter 测试启动器在上一轮未能建立有效连接，因此浏览器测试不作为本次通过证据；完整跨平台发布构建由 GitHub Actions 负责。
