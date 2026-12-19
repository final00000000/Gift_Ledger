# 发布版本填写规则

本文档说明 `pubspec.yaml`、GitHub Actions `publish-updates.yml` 手动发布参数，以及 Android `versionCode` 的填写规则。

当前 stable 为 `2.0.0+2000099`，GitHub Release tag 为 `v2.0.0`，已于 2026-12-19 公开。上一稳定版本为 `1.5.3+1050399`（`v1.5.3`）。

标签发布由 `publish-updates.yml` 统一构建 Android、Windows 和 iOS。各平台先将附件上传到 Release 草稿，四个安装包全部到齐后再公开发布，随后更新应用内更新清单，以兼容 GitHub 不可变 Release。

单独运行 iOS 工作流仍会生成 Actions 构建产物，填写 `release_tag` 时会上传到对应 Release 草稿。正式公开完整版本通过 `publish-updates.yml` 完成。

`v1.4.2` 因旧流程提前公开不可变 Release 导致附件上传失败，已标记发布未完成，后续使用 `v1.4.3`。

---

## 1. 规则目标

当前版本规则的目标是：

- `versionCode` 不再跟 GitHub Actions 的 run number 绑定
- 同一核心版本下，**stable 永远高于 beta**
- `patch >= 10` 时，`versionCode` 仍保持单调递增
- 避免手动选择 `beta` 却发布出错误版本
- Android 发布产物固定收敛为 **ARMv7 / ARM64 两个 APK**

---

## 2. Android versionCode 规则

### 2.1 计算公式

```text
versionCode = major * 1_000_000
            + minor * 10_000
            + patch * 100
            + stage
```

其中：

- `stable`：`stage = 99`
- `beta.N`：`stage = 01..98`

### 2.2 示例

- `1.4.0` → `1040099`
- `1.4.0-beta.1` → `1040001`
- `1.4.0-beta.2` → `1040002`
- `1.3.10` → `1031099`

### 2.3 约束

- `minor` 必须 `< 100`
- `patch` 必须 `< 100`
- `beta` 序号必须在 `1..98`
- 当前只支持 `stable` 与 `beta.N`

---

## 3. pubspec.yaml 如何填写

### 3.1 stable 版本

`pubspec.yaml` 中始终填写**当前主线 stable 版本**：

```yaml
version: 1.4.0+1040099
```

### 3.2 beta 版本

beta 发布时，**不需要把 `pubspec.yaml` 改成 beta**。

例如要发 `1.4.0-beta.2`：

```yaml
version: 1.4.0+1040099
```

真正的 beta 版本号与 build number 由 GitHub Actions 发布参数覆盖。

---

## 4. GitHub Actions 手动发布如何填写

工作流文件：

```text
.github/workflows/publish-updates.yml
```

### 4.1 发布 stable

建议填写：

- `channel`: `stable`
- `release_tag`: 留空，或填写 `v1.4.0`
- `release_notes`: 按需填写

示例：

```text
channel = stable
release_tag = v1.4.0
release_notes = 新增现代礼簿五项功能，完善隐私与更新链路
```

### 4.2 发布 beta

必须填写完整的 prerelease tag：

- `channel`: `beta`
- `release_tag`: **必须**是 `v1.4.0-beta.1`、`v1.4.0-beta.2` 这种格式
- `release_notes`: 按需填写

示例：

```text
channel = beta
release_tag = v1.4.0-beta.2
release_notes = 测试包：验证应用内更新链路
```

### 4.3 beta 禁止的错误填法

```text
channel = beta
release_tag = 留空
```

原因：系统不会再自动猜测 `-beta` 或 `.1`，避免发布出语义错误的版本。

---

## 5. 发布后产物命名示例

### Android

```text
gift_ledger-stable-android-v1.4.0-build1040099-armeabi-v7a.apk
gift_ledger-stable-android-v1.4.0-build1040099-arm64-v8a.apk

gift_ledger-beta-android-v1.4.0-beta.2-build1040002-armeabi-v7a.apk
gift_ledger-beta-android-v1.4.0-beta.2-build1040002-arm64-v8a.apk
```

说明：

- 不再发布 `universal.apk`
- 不再发布 `x86 / x86_64`
- update manifest 顶层 `downloadUrl` 指向 `arm64-v8a.apk`
- 新客户端会优先读取 `variants.armeabi-v7a` / `variants.arm64-v8a`
- 旧版若只读取顶层链接，将拿到 `arm64-v8a.apk`，因此仓库发布链路默认面向 ARM 设备

### Windows

```text
gift_ledger-stable-windows-v1.4.0-build1040099-setup.exe
gift_ledger-beta-windows-v1.4.0-beta.2-build1040002-setup.exe
```

---

## 6. 为什么 stable 要用 99

同一核心版本下，stable 的 build number 始终大于 beta，例如：

- `1.4.0-beta.2 = 1040002`
- `1.4.0 = 1040099`

这样可避免同核心 beta 升级到 stable 时因 versionCode 倒退而被拒绝；Android 覆盖安装仍要求签名一致。

---

## 7. 发布前检查清单

发布前请确认：

- `pubspec.yaml` 中 stable 版本号已更新
- `pubspec.yaml` 中 build number 符合公式
- stable 发布时，`release_tag` 与 stable 版本一致
- beta 发布时，`release_tag` 使用完整 prerelease 格式
- `release_notes` 已填写本次更新说明
- Android Release 中只包含 `armeabi-v7a` / `arm64-v8a`
- 产物名称中的 `version` / `build` 与目标版本一致
- Android 覆盖升级需签名一致；发布构建必须使用固定 release keystore，缺少签名 secrets 时 CI 必须失败
- Android 发布 secrets（`ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD`）已配置，keystore 已离线备份
- 若本次是首个固定签名版本，发布说明需写明 1.4.0 及更早版本先导出备份、卸载旧版再安装新包
- iOS 如随版本提供 unsigned IPA，必须填写相同 `release_tag`，并注明需自行签名后安装

---

## 8. 快速对照表

### stable

```text
pubspec.yaml  = 1.4.0+1040099
channel       = stable
release_tag   = v1.4.0（可留空）
产物版本      = 1.4.0 / 1040099
```

### beta

```text
pubspec.yaml  = 1.4.0+1040099
channel       = beta
release_tag   = v1.4.0-beta.2（必填）
产物版本      = 1.4.0-beta.2 / 1040002
```
