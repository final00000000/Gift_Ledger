# Release Notes - v1.5.3

## 🎉 随礼记 v1.5.3

2026-12-17 发布 · stable 通道 · Build 1050399

## ✨ 新增与优化
- 🪟 **更新弹窗紧凑一屏展示**：压缩弹窗内边距与控件间距，更新说明只提炼新增、优化和修复要点，最多展示 5 行并省略超出内容；弹窗高度限制为屏幕的 82% 且不超过 560，小屏设备也能一屏完整看到更新说明与操作按钮。
- ⚡ **GitHub 下载加速**：GitHub Release 安装包优先通过内置镜像下载，镜像失败或校验不通过时自动切换下一个源，全部镜像失败后再回退 GitHub 原始直连；每个源都会进行 SHA-256 校验，下载停滞超时后自动切换，非 GitHub 地址保持直连。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v1.5.3-build1050399-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v1.5.3-build1050399-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v1.5.3-build1050399-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v1.5.3-build1050399-unsigned.ipa`

## 💾 升级与安装

- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。
- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，升级时需先完成备份，再卸载旧版并安装新包。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。

## ✅ 验证

- `test/update` 更新弹窗与下载安装定向回归共 109 项测试通过。
- `flutter analyze` 检查本次改动的更新弹窗与下载器文件无问题。
- 已重新构建 Android ARM64 调试包并覆盖安装到 OnePlus 9 Pro（Android 14）。
- 完整跨平台发布构建由 GitHub Actions 负责。
