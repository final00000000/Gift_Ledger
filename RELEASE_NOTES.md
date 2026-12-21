# Release Notes - v2.0.1

## 🎉 随礼记 v2.0.1

2026-12-21 发布 · stable 通道 · Build 2000199

## ✨ 新增与优化
- 🔐 **本地调试复用发布签名**：本地存在固定发布密钥库时，Android `debug` 与 `profile` 构建自动复用同一发布签名，避免日常真机调试包与线上更新包签名冲突；无发布密钥环境仍自动回退默认调试签名。

## 🐛 修复
- 🐛 **更新弹窗说明滚动**：移除首页更新弹窗说明摘要的 5 行截断限制，在安全高度上限内固定顶部标题/状态与底部操作按钮，仅更新说明正文区域支持局部上下滑动与滚动条提示。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v2.0.1-build2000199-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v2.0.1-build2000199-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v2.0.1-build2000199-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v2.0.1-build2000199-unsigned.ipa`

## 💾 升级与安装

- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。
- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，升级时需先完成备份，再卸载旧版并安装新包。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。

## ✅ 验证

- `test/update` 更新弹窗与下载安装定向回归共 110 项测试通过；28 项 Python 发布工具测试通过。
- `flutter analyze` 检查更新弹窗与相关测试文件零问题。
- 已在本地验证 Android `debug` 构建产物的 SHA-256 签名证书与固定发布证书一致，并在 OnePlus 9 Pro（Android 14）真机验证更新弹窗局部滑动体验。
- 完整跨平台发布构建由 GitHub Actions 负责。
