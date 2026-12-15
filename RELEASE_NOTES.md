# Release Notes - v1.5.1

## 🎉 随礼记 v1.5.1

待发布 · stable 通道 · Build 1050199

本次小版本优化联系人管理，支持安全删除不再需要的联系人。

## 👤 联系人管理

- 在联系人详情页的“整理联系人”菜单中选择“删除联系人”。
- 删除前会显示联系人关联的往来记录数量，并要求再次确认。确认后联系人及其往来记录一并删除。
- 如果联系人仍关联已封账活动，应用会阻止删除并列出相关活动。重新开启活动后可再次操作。

## 📦 Android Release 包

- ARMv7：`gift_ledger-stable-android-v1.5.1-build1050199-armeabi-v7a.apk`
- ARM64：`gift_ledger-stable-android-v1.5.1-build1050199-arm64-v8a.apk`
- 两个 APK 均使用项目固定 Release 签名，版本名为 `1.5.1`；设备架构对应的 versionCode 分别为 `1051199` 和 `1052199`。
- SHA-256 校验值见 `releases/android/v1.5.1/SHA256SUMS.txt`。

## ✅ 验证

- 联系人页、原生存储与 Web 存储定向测试共 31 项通过。
- `flutter analyze --no-pub` 无 error / warning，保留 13 条 info 提示；命令因 info 项返回退出码 1。
- Release APK 已本地构建并完成版本与签名校验，尚未上传 GitHub Release，也未写入应用内更新清单。
