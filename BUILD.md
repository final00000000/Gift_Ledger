# 🔨 构建指南

本文档说明如何在本地与 GitHub Actions 中构建随礼记。

当前 stable 版本：`1.4.0+1040099`，Release tag：`v1.4.0`。

---

## 📋 前置要求

- **Flutter SDK**：推荐使用已验证且 CI 固定的 3.38.6
- **Git**：用于克隆仓库
- **Android**：Android Studio / Android SDK（API 21+）
- **Windows**：Visual Studio 2022（含 C++ 桌面开发工具）
- **iOS**：macOS + Xcode 14+ + CocoaPods

---

## 🚀 快速开始

```bash
git clone https://github.com/final00000000/Gift_Ledger.git
cd Gift_Ledger
flutter pub get
flutter doctor
```

---

## 📦 Android 构建

### 关键规则

- **正式发布只产出两个 split APK**
- **仅保留 `armeabi-v7a` / `arm64-v8a`**
- **不再发布 `x86 / x86_64 / universal.apk`**
- 本地与 CI 都遵循同一 ABI 约束
- 正式发布的 ABI 约束统一由构建命令与 GitHub Actions 参数控制：
  - `--split-per-abi`
  - `--target-platform android-arm,android-arm64`

### 发布签名（固定 release keystore）

Android 正式发布必须使用固定的 release keystore；只有签名一致才能覆盖安装。
使用每次构建临时生成的调试签名会导致应用内更新被系统拒绝。

本地构建前在 `android/key.properties`（已被 `.gitignore` 忽略）中配置：

```properties
storeFile=D:/path/to/gift-ledger-release.jks
storePassword=******
keyAlias=gift-ledger
keyPassword=******
```

未配置时，`release` 构建会回退到调试签名，仅可用于本地验证，**不能发布，也不能用于覆盖升级**。

GitHub Actions `publish-updates.yml` 从仓库 secrets 读取签名信息：

- `ANDROID_KEYSTORE_BASE64`：keystore 文件的 base64（Git Bash 可用 `base64 -w0 gift-ledger-release.jks`）
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

缺少任一 secret 时 Android 发布任务会直接失败；构建完成后还会校验 APK 签名证书与 keystore 一致，
避免再次产出无法覆盖安装的包。

> ⚠️ **1.4.0 及更早版本使用调试签名，对应私钥未保存，无法复用。**
> 从这些版本首次升级到固定签名版本时，系统会拒绝覆盖安装。请先导出完整 JSON 备份
> （已有凭证时确认图片包含在备份中），再卸载旧版并安装新包；此后的版本可直接覆盖升级。

**请离线备份 release keystore 与密码；丢失后将无法再为已安装用户提供覆盖升级。**

### 本地构建：按 ABI 拆分 APK

```bash
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64
```

输出：

- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

### 本地构建：AAB

```bash
flutter build appbundle --release
```

### 发布产物命名约定

GitHub Actions `publish-updates.yml` 会产出：

- `gift_ledger-<channel>-android-v<version>-build<build>-armeabi-v7a.apk`
- `gift_ledger-<channel>-android-v<version>-build<build>-arm64-v8a.apk`

说明：

- update manifest 顶层 `downloadUrl` 固定指向 `arm64-v8a.apk`
- 新版客户端优先读取 manifest 中的 `variants`，按设备 ABI 下载对应 split APK
- 旧版客户端若只认识顶层 `downloadUrl`，会默认拿到 arm64 包，因此**不再承诺兼容旧的 universal 更新链路**

---

## 🪟 Windows 构建

### 发布版本

```bash
flutter build windows --release
```

输出：`build/windows/x64/runner/Release/`

### 打包为安装器

```bash
flutter build windows --release
iscc ^
  /DAppVersion=1.4.0 ^
  /DAppBuild=1040099 ^
  /DAppChannel=stable ^
  /DOutputBaseName=gift_ledger-stable-windows-v1.4.0-build1040099-setup ^
  windows/installer/GiftLedger.iss
```

---

## 🔄 Android / Windows 内置更新发布

### manifest 地址

```text
https://raw.githubusercontent.com/final00000000/Gift_Ledger/master/releases/update-manifest.json
```

### 工作流

```text
.github/workflows/publish-updates.yml
```

职责：

1. 构建 Android split APK（仅 `armeabi-v7a` / `arm64-v8a`）
2. 构建 Windows 安装器
3. 上传 GitHub Release 资产
4. 生成并提交 `releases/update-manifest.json`
5. 为 Android 写入 `variants`，让客户端按 ABI 下载对应安装包

正式更新源与 manifest 回写均使用默认分支 `master`。
版本同步工作流从 `pubspec.yaml` 更新 `version.json`；发布前仍需同步 README、CHANGELOG 和 RELEASE_NOTES。

### 本地生成 manifest

```bash
python tool/generate_update_manifest.py   --input tool/release/update_release_matrix.sample.json   --output releases/update-manifest.json
```

---

## 🌐 Web 构建

```bash
flutter build web --release
```

输出：`build/web/`

当前 Release 不提供 Web ZIP，请自行构建并部署该目录。

---

## 🍎 iOS 构建

> **注意**：iOS 提供的是**未签名 IPA**，仅适用于开发者自行签名、重打包或验证；不支持 App 内更新。

### 本地无签名校验构建

```bash
flutter pub get
flutter build ios --release --no-codesign
```

### GitHub Actions 构建未签名 IPA

工作流：

```text
.github/workflows/ios_build.yml
```

说明：

- 在 `macos-latest` 上执行 `flutter build ios --release --no-codesign`
- 自动导出未签名 IPA
- 可选择上传为 GitHub Actions Artifact
- 如填写 `release_tag`，会额外上传到对应 GitHub Release

发布本次 IPA 时填写 `channel=stable`、`release_tag=v1.4.0`，产物为
`gift_ledger-stable-ios-v1.4.0-build1040099-unsigned.ipa`。
未签名 IPA 需自行签名后安装，不属于 App Store / TestFlight 分发，也不写入更新清单。

---

## 📝 版本号规则

版本与 build number 的填写规则见：

```text
docs/RELEASE_VERSION_RULES.md
```

重点：

- `pubspec.yaml` 始终保存当前 stable 版本
- Android `versionCode` 不跟 GitHub Actions run number 绑定
- beta 发布必须填写完整 `release_tag`

---

## 🔧 常见问题

### Android 构建后为什么只有两个 APK？

因为当前正式发布只保留：

- `armeabi-v7a`
- `arm64-v8a`

`x86 / x86_64 / universal.apk` 已从正式发布链路中移除，ABI 由发布命令显式约束。

---

## 📄 相关文档

- 中文构建说明：`BUILD.md`
- 英文构建说明：`docs/BUILD_EN.md`
- 版本规则：`docs/RELEASE_VERSION_RULES.md`
