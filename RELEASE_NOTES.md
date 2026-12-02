# Release Notes - v1.4.1

## 🎉 随礼记 v1.4.1

发布日期：2026-12-02 · 通道：stable · Build：1040199

本次版本重点打磨全局弹窗与手势体验、统一 Android 开屏与沉浸式系统栏、升级移动端凭证相册与提醒话术库，并正式启用 Android 固定发布签名。

## ✨ 新增与优化

- 🎨 **全局弹窗与选择面板升级**：重绘 `AppDialog` 与 `showAppChoiceSheet`，统一分类、收付款渠道、导出导入及操作菜单风格，支持窄屏大字滚动与全弹窗任意区域下拉关闭。
- 🖼️ **全新移动相册选图**：凭证档案在 Android / iOS 接入 `wechat_assets_picker` 浅色主题相册（3 列分页缩略图与红白视觉统一），桌面与 Web 自动回退文件选择器。
- 💬 **提醒话术模板库**：新增 8 种风格话术（上限提升至 20 条），支持自定义“我的活动”、模糊金额开关、实时预览、复制与分享，取消分享不计入提醒次数。
- 🚀 **统一开屏与流畅度**：移除冗余 `SplashActivity` 跳板，改为单入口直启并由 `BrandSplashOverlay` 无缝承接居中 Logo 与品牌文案；主导航标签按需挂载，时间线移除 `IntrinsicHeight` 提升滚动帧率。

## 🐛 修复

- 📱 **沉浸式状态栏与导航栏**：Android 开启边到边透明状态栏，修复收礼/送礼/全部记录页及二级页面顶部状态栏与底部导航栏不沉浸的问题。
- 🔄 **下拉刷新跳闪**：修复统计分析、首页、待处理及活动簿等页面下拉刷新时整页重载闪屏。
- 🌐 **跨平台兼容**：修复 iOS 版本展示为“未知”、补齐 iOS/iPad 分享锚点与照片权限声明；待处理清单桌面端另存为、Web 端浏览器直接下载；修复 Web 与非支持平台关于页误报更新失败。
- 🔐 **Android 固定发布签名**：Release 构建改用固定 keystore 并校验签名指纹，补齐 Android 11+ 安装器与相册包可见性声明。

## 📦 发布产物

- Android ARMv7：`gift_ledger-stable-android-v1.4.1-build1040199-armeabi-v7a.apk`
- Android ARM64：`gift_ledger-stable-android-v1.4.1-build1040199-arm64-v8a.apk`
- Windows 安装器：`gift_ledger-stable-windows-v1.4.1-build1040199-setup.exe`
- iOS 未签名 IPA：`gift_ledger-stable-ios-v1.4.1-build1040199-unsigned.ipa`

## 💾 升级与安装说明

- **升级前先导出完整 JSON 备份并保存到应用之外**；已有凭证时，确认备份包含图片。
- **Android 1.4.0 及更早版本使用调试签名**，首次升级到 `v1.4.1`（固定签名）需先完成备份，卸载旧版后再安装新包；自 `v1.4.1` 起可直接覆盖升级。
- Windows 使用安装器安装或升级，支持应用内检查与下载安装。
- **iOS IPA 未签名，需自行签名后安装**；不支持 App 内更新。

查看 [完整更新日志](https://github.com/final00000000/Gift_Ledger/blob/v1.4.1/CHANGELOG.md) 与 [跨平台复查记录](https://github.com/final00000000/Gift_Ledger/blob/v1.4.1/docs/CROSS_PLATFORM_VALIDATION.md)。
