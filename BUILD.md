# 🔨 构建指南

本文档说明如何在本地与 GitHub Actions 中构建随礼记。

当前 stable 版本：`1.5.2+1050299`，Release tag：`v1.5.2`。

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

本地构建优先从应用仓库旁的 `Gift_Ledger-signing/keystore.properties`
读取签名配置及密钥，因此无需把私钥复制到应用工作区。默认目录结构为：

```text
Android/
├── Gift_Ledger/
└── Gift_Ledger-signing/
    ├── keystore.properties
    └── gift-ledger-release.jks
```

签名仓库路径可通过 `GIFT_LEDGER_SIGNING_REPO` 覆盖。没有该仓库时，也可在
`android/key.properties`（已被 `.gitignore` 忽略）中配置：

```properties
storeFile=D:/path/to/gift-ledger-release.jks
storePassword=******
keyAlias=gift-ledger
keyPassword=******
```

`storeFile` 相对 `android/` 解析，也可填写正斜杠绝对路径。环境变量
`ANDROID_KEYSTORE_PATH`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、
`ANDROID_KEY_PASSWORD` 可覆盖对应配置。缺少配置时，`release` 构建直接失败，
不会回退到临时调试签名；普通 debug 构建不需要发布密钥。

本机从 stash 恢复的 `android/signing-certificate.sha256` 记录历史本地验证证书。
它用于保护本地已安装测试包的升级身份，**不代表 GitHub 正式发布证书**。
需要使用另一份已有发布密钥时，将它的公开 SHA-256 指纹设置为
`ANDROID_SIGNING_CERT_SHA256`；Gradle 会在构建前校验私钥可读取且证书一致。
不要更换现有发布密钥来绕过签名不一致。

GitHub Actions `publish-updates.yml` 从仓库 secrets 读取签名信息：

- `ANDROID_KEYSTORE_BASE64`：keystore 文件的 base64（Git Bash 可用 `base64 -w0 gift-ledger-release.jks`）
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

缺少任一 secret 时 Android 发布任务会直接失败。CI 从上述既有 keystore 读取指纹，
传给 Gradle，构建完成后再次校验 APK 签名证书与 keystore 一致。
CI 不采用开发机的本地验证证书，也不会自动修改仓库 Secrets。

> 公开 `1.4.0` 及更早版本与当前固定发布签名可能不同，历史本地包又可能使用另一证书。
> 是否能覆盖安装应以旧包和新包的实际签名为准。签名不一致时先将完整 JSON 备份
> （含凭证图片）保存到应用之外，再决定迁移方式；不要通过自动卸载或清空数据绕过失败。

**请离线备份 release keystore 与密码；丢失后将无法再为已安装用户提供覆盖升级。**

### 本地构建：按 ABI 拆分 APK

```bash
flutter build apk --release --split-per-abi --target-platform android-arm,android-arm64
```

输出：

- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

本地验证 APK 可使用公开指纹文件检查（需配置 `ANDROID_HOME` 或传 `--apksigner`）：

```bash
python tool/verify_android_signing.py build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

检查正式发布证书时用 `--expected <公开指纹文件>` 明确指定。
`tool/setup_android_signing.ps1` 仅供无现有配置时迁移匹配该本地指纹的历史证书，
会拒绝覆盖已有 keystore 或配置；它不是生成或替换正式发布密钥的步骤。

### 原生外观与模拟器验证

- Android 保留单 `MainActivity` 入口和 Flutter 品牌过渡，原生外观通道同步系统栏。
- Android 12+ 的系统启动屏先使用系统深浅资源；Activity 启动后恢复应用手动选择，
  不宣称系统启动屏在进程启动前已经读取应用偏好。
- iOS 的启动资源跟随系统，应用运行后使用窗口外观覆盖同步手动选择。
- Windows 标题栏和 Web 首屏／浏览器主题色均接收应用选择；跟随系统时响应系统变化。
- 模拟器验证可构建 `flutter build apk --release --target-platform android-x64`，
  安装前核对已有包签名，使用 `adb install -r` 保留数据；模拟器包不作为正式发布资产。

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
  /DAppVersion=1.5.2 ^
  /DAppBuild=1050299 ^
  /DAppChannel=stable ^
  /DOutputBaseName=gift_ledger-stable-windows-v1.5.2-build1050299-setup ^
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

发布本次 IPA 时填写 `channel=stable`、`release_tag=v1.5.2`，产物为
`gift_ledger-stable-ios-v1.5.2-build1050299-unsigned.ipa`。
未签名 IPA 需自行签名后安装，不属于 App Store / TestFlight 分发，也不写入更新清单。

---

## 🚀 发布前同步

发布新版本前运行：

```bash
python tool/prepare_release.py --version 1.6.0 --date 2026-12-20
```

脚本会同步 `pubspec.yaml`、`version.json`、`CHANGELOG.md`、`README.md`、`README_EN.md`、`RELEASE_NOTES.md`、`BUILD.md`、`docs/BUILD_EN.md` 和 `docs/RELEASE_VERSION_RULES.md` 中的版本号、build number、发布日期与产物名称。`--check` 只检查差异不写入。

更新日志正文会根据上次发布 tag 之后到当前 HEAD 的 gitmoji 提交自动生成：`feat` / `perf` / `refactor` / `style` 归入“新增与优化”，`fix` / `revert` 归入“修复”，`docs` / `ci` / `chore` / `test` / `build` / `release` 不写入用户日志。默认自动取最近 `v*` tag，也可用 `--since <tag或提交>` 指定起点；`CHANGELOG.md` 中人工维护的“验证”等段落会保留。`README_EN.md` 仍自动插入版本标题和完整日志链接，英文要点需要人工补充。

`releases/update-manifest.json` 由 `v*` tag 触发的 `publish-updates.yml` 在 Release 产物公开后自动回写，不需要本地手改。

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
