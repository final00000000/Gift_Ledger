# 📱 随礼记 - 礼金收支追踪管理

<div align="center">

![版本](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com%2Ffinal00000000%2FGift_Ledger%2Fmaster%2Fversion.json&query=%24.version&label=%E7%89%88%E6%9C%AC&color=blue)
![Flutter](https://img.shields.io/badge/Flutter-3.38.6-02569B?logo=flutter)
![License](https://img.shields.io/badge/License-MIT-green.svg)
![平台](https://img.shields.io/badge/平台-Android%20%7C%20Windows%20%7C%20Web%20%7C%20iOS-lightgrey)

一款简洁优雅的礼金收支管理应用，帮助你轻松记录和追踪人情往来。
Android / Windows 版本现已支持 **App 内置更新检查**。

[English](./README_EN.md) | 简体中文

</div>

---

## 📑 目录

- [下载安装](#-下载安装)
- [功能特性](#-功能特性)
- [未来计划](#-未来计划)
- [应用截图](#-应用截图)
- [技术栈](#-技术栈)
- [更新日志](#-更新日志)
- [构建指南](#-构建指南)
- [反馈与支持](#-反馈与支持)

---

## 🚀 下载安装

| 平台 | 下载链接 | 说明 |
|------|----------|------|
| **Android** | [📦 APK 下载](https://github.com/final00000000/Gift_Ledger/releases/latest) | 支持 App 内更新；Release 仅提供 ARMv7 / ARM64 两种 APK，不再提供 x86 / x86_64 包 |
| **Windows** | [📦 EXE 安装器下载](https://github.com/final00000000/Gift_Ledger/releases/latest) | 推荐使用安装器升级，支持 App 内拉起安装流程 |
| **Web** | [🔨 本地构建](./BUILD.md#-web-构建) | 构建后部署到静态托管；当前 Release 不提供 Web ZIP |
| **iOS** | [📦 IPA 下载](https://github.com/final00000000/Gift_Ledger/releases/latest) | 提供未签名 IPA，仅供开发者自行签名或验证使用；不支持 App 内更新 |

升级前请导出完整 JSON 备份；已有凭证时确认备份包含图片。
**1.4.0 及更早版本使用调试签名**，首次升级到固定签名版本需先备份，再卸载旧版并安装新包；
从固定签名版本起可直接覆盖升级。
安装前请阅读[本次发布说明](./RELEASE_NOTES.md)；iOS IPA 需自行签名后安装。

---

## ✨ 功能特性

- **收支概览**：可视化统计与趋势图表
- **快速记账**：多事由/关系/农历日期支持
- **人情往来**：联系人档案、别名搜索、同名身份选择、人工合并与还礼提醒
- **活动簿**：名单粘贴核对、批量录入、渠道核账与封账
- **凭证附件**：图片凭证、缩略图预览与随完整备份恢复
- **数据备份**：Excel/JSON 导出，JSON 恢复预检、去重与恢复前快照
- **隐私保护**：同时遮挡姓名、金额、备注、搜索词、编辑表单和凭证
- **应用更新**：Android / Windows 支持启动自动检查、设置页手动检查、版本忽略与红点提醒
- **主题外观**：支持浅色、深色和跟随系统，Android、iOS、Windows、Web 外壳同步系统外观
- **流光刷新**：首页、统计、联系人、活动簿、待处理和记录列表统一双轨刷新动画，失败时保留旧内容并支持重试
- **高效统计**：统计页使用聚合查询，隐藏标签页暂停全量刷新，优化大账本和 Web IndexedDB 的读取路径

### 更新通道说明

- 默认通道为 **stable**
- 可在设置页手动开启 **beta**
- beta 用户优先接收 beta 版本；若没有更高 beta，则回退检测 stable
- 勾选“这个版本不再提示”后，该版本不再弹窗，但仍保留红点与轻提示

详细说明见：[docs/FEATURES.md](./docs/FEATURES.md)

---

## 🗺️ 未来计划

- **云端同步**：支持多设备同步，并提供清晰的冲突处理与恢复入口。
- **大数据量体验**：继续优化 Web 存储、统计查询和备份恢复在大账本下的响应速度。
- **跨平台验证**：补齐 Android、iOS、Windows 真机覆盖升级和更多端到端自动化验证。
- **数据迁移能力**：持续完善备份格式兼容、迁移提示和可选导出能力。

以上是当前方向，具体范围会随实际验证结果调整。

---

## 📸 应用截图

<details>
<summary>点击展开查看应用截图</summary>

以下截图来自应用真实页面，使用测试用的示例账本数据。

| 首页 | 记录列表 |
|:---:|:---:|
| ![首页](screenshots/home.png) | ![记录列表](screenshots/records.png) |

| 添加礼金 | 数据统计 |
|:---:|:---:|
| ![添加礼金](screenshots/add_record.png) | ![数据统计](screenshots/statistics.png) |

| 联系人名册 | 活动礼簿 |
|:---:|:---:|
| ![联系人名册](screenshots/contacts.png) | ![联系人往来档案](screenshots/contact_detail.png) |

| 活动礼簿 | 活动批量录入 |
|:---:|:---:|
| ![活动礼簿](screenshots/event_book.png) | ![活动批量录入](screenshots/batch_add.png) |

| 粘贴名单并核对 | 渠道核账 |
|:---:|:---:|
| ![粘贴名单核对](screenshots/paste_reconciliation.png) | ![活动渠道核账](screenshots/reconciliation.png) |

| 备份恢复预检 | 设置与主题外观 |
|:---:|:---:|
| ![备份恢复预检](screenshots/backup_restore.png) | ![设置与主题外观](screenshots/settings.png) |

</details>

---

## 🛠️ 技术栈

- **框架**: Flutter 3.38.6（当前验证与发布版本）
- **语言**: Dart（随 Flutter SDK）
- **数据库**: SQLite (sqflite)
- **UI 设计**: Material Design 3
- **数据导出**: Excel / JSON

---

## 📋 更新日志

**v1.5.1 (2026-12-16)**
- 👤 支持在联系人详情页安全删除联系人，删除前提示关联记录数量，仍关联已封账活动时阻止删除
- 🔔 更新弹窗按发布说明提炼新增与修复要点，过滤 APK、构建号等发布元数据
- 🔐 安全存储失败时保持隐藏并允许重试，后台初始化异常隔离，修复页面销毁后的异步状态更新
- 🔄 修复吸附标题展开与列表回顶被误计为下拉刷新，仅按顶部越界距离触发刷新
- 🎁 还礼关联改为双向同步并校验备份关联完整性，备份与导入金额限制最多两位小数
- 🧪 补充刷新手势、安全解锁、备份校验、存储、更新弹窗和页面生命周期回归测试

**v1.5.0 (2026-12-14)**
- 🎨 新增浅色、深色和跟随系统三种主题模式，覆盖页面、弹层、相册预览和平台启动外壳，并保留切换中的表单与业务状态
- ✨ 统一首页、统计、联系人、活动簿、待处理和记录列表的红金双轨刷新交互，补齐失败保留、重试、隐藏标签页和减少动画处理
- ⚡ 统计页改用聚合读取，优化 Web IndexedDB 的读写分层，避免隐藏页面重复刷新并改善大账本访问路径
- 🔐 本地发布签名改为独立签名仓库优先，构建前校验证书指纹，降低误用调试签名发布的风险
- 🧪 补充主题、刷新、统计、导入导出和安全解锁回归测试

**v1.4.0 (2026-11-29)**
- ✨ 新增联系人档案与合并、活动核账与封账、名单粘贴、图片凭证、可靠备份恢复
- 🔐 隐藏金额时同步遮挡姓名、备注、搜索与凭证等敏感内容
- 🎨 重绘五项功能界面，统一暖白、朱红的现代礼簿风格，并适配窄屏与大字
- ⚡ 减少重复刷新、批量查询与图片读取开销；大数据性能边界见压测报告
- 🐛 修复正式更新源分支与版本同步脚本，沿用 Android / Windows / iOS 产物命名

**v1.3.2 (2026-03-26)**
- ✨ 列表卡片展示备注摘要与状态标记，补齐自定义内容外显
- ✨ 添加记录页支持多行备注、字数限制与更稳定的备注保存
- ✨ 设置页 / 关于页整合更新入口，支持红点提示与版本忽略
- 🐛 修复取消安装后二次拉起、Windows 安装器构建失败等更新链路问题
- 📦 统一 Android / Windows 发布产物命名、版本规则与更新清单生成，并收敛 Android 发布架构

**v1.2.8 (2026-02-28)**
- 设置页顶部添加 GitHub 跳转按钮
- 构建工具升级（AGP 8.9.1 / Gradle 8.11.1）

👉 [查看完整更新日志](./CHANGELOG.md)

---

## 🔨 构建指南

构建与发布请参考：[BUILD.md](./BUILD.md)

---

## 💬 反馈与支持

- 🐛 [提交 Issue](https://github.com/final00000000/Gift_Ledger/issues)
- ⭐ 如果这个项目对你有帮助，请给我们一个 Star
