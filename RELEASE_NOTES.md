# Release Notes - v1.5.2

## 🎉 随礼记 v1.5.2

2026-12-16 发布 · stable 通道 · Build 1050299

本次小版本聚焦主题外观、开屏一致性和全 Tab 返回退出确认，并修复统计、设置页首次返回直接退出的问题。

## ✨ 新增与优化
- 🎨 **主题外观**：主题模式选择改为纵向选项布局，暗色主题统一为暖墨背景、朱红主色与金色点缀，并关闭 Material 3 surface tint。
- ✨ **两次返回退出**：首页、统计和设置 Tab 统一支持两次返回退出确认；首次返回显示提示，2 秒内再次返回才退出，切换 Tab 或超时后自动重置确认状态。

## 🐛 修复
- 🐛 **开屏一致性**：修复 Flutter 开屏文字字体回退问题，并统一 Android / iOS 原生启动图的品牌 Logo、显示尺寸与深浅色背景。
- 🐛 **Tab 返回提示**：修复统计和设置 Tab 首次返回直接退出、未显示“再返回一次退出随礼记”提示的问题。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v1.5.2-build1050299-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v1.5.2-build1050299-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v1.5.2-build1050299-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v1.5.2-build1050299-unsigned.ipa`

## 💾 升级与安装

- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。
- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，升级时需先完成备份，再卸载旧版并安装新包。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。

## ✅ 验证

- 返回退出确认、主题模式与设置布局、开屏覆盖层定向回归共 32 项测试通过。
- `flutter analyze --no-pub` 无 error / warning，保留 13 条既有 info 提示。
- 已在 OnePlus 9 Pro（Android 14）真机验证三个 Tab 的首次返回提示、2 秒内二次返回退出、超时重置和切换 Tab 重置。
- 完整跨平台发布构建由 GitHub Actions 负责。
