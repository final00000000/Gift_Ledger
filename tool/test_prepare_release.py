import importlib.util
import json
import os
import pathlib
import shutil
import subprocess
import tempfile
import unittest

MODULE_PATH = pathlib.Path(__file__).with_name("prepare_release.py")
SPEC = importlib.util.spec_from_file_location("prepare_release", MODULE_PATH)
MODULE = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(MODULE)

FIXTURE_COMMITS = [
    "📝 docs(release): 记录校验结果",
    "✨ feat(contacts): 支持安全删除联系人",
    "chore: sync update manifest",
    "🐛 fix(security): 安全存储初始化失败可重试",
    "🧪 test: 补充安全解锁回归测试",
    "🔧 ci(release): 自动提交信息统一为 gitmoji 风格",
    "🐛 fix(ui): 页面销毁后避免异步回调更新已卸载组件",
]


def fixture_files() -> dict[str, str]:
    return {
        "pubspec.yaml": (
            "name: gift_ledger\n"
            "# build number 规则：稳定版 1.5.1 -> 1050199；预发布版 1.5.0-beta.2 -> 1050002。\n"
            "version: 1.5.1+1050199\n"
        ),
        "version.json": '{"version":"1.5.1"}\n',
        "CHANGELOG.md": (
            "# 更新日志\n\n"
            "## [未发布]\n\n"
            "### 计划中\n"
            "- 数据云同步\n\n"
            "## [1.5.1] - 待发布\n\n"
            "### 新增与优化\n"
            "- 👤 旧的人工条目会被提交生成内容替换。\n\n"
            "### 修复\n"
            "- 🔒 旧的人工修复条目。\n\n"
            "### 验证\n"
            "- 定向测试 31 项通过。\n\n"
            "## [1.5.0] - 2026-12-14\n\n"
            "### 新增与优化\n"
            "- 🎨 三种主题模式。\n"
        ),
        "README.md": (
            "# 随礼记\n\n"
            "## 📋 更新日志\n\n"
            "**v1.5.0 (2026-12-14)**\n"
            "- 🎨 旧版本说明\n\n"
            "👉 [查看完整更新日志](./CHANGELOG.md)\n"
        ),
        "README_EN.md": (
            "# Gift Ledger\n\n"
            "## 📋 Changelog\n\n"
            "**v1.5.0 (2026-12-14)**\n"
            "- Old release note\n\n"
            "👉 [Full changelog](./CHANGELOG.md)\n"
        ),
        "RELEASE_NOTES.md": (
            "# Release Notes - v1.5.0\n\n"
            "## 🎉 随礼记 v1.5.0\n\n"
            "待发布 · stable 通道 · Build 1050099\n\n"
            "## 👤 旧功能\n\n"
            "- 旧的手工发布说明。\n\n"
            "## 📦 Android Release 包\n\n"
            "- ARMv7：`gift_ledger-stable-android-v1.5.0-build1050099-armeabi-v7a.apk`\n"
            "- ARM64：`gift_ledger-stable-android-v1.5.0-build1050099-arm64-v8a.apk`\n"
            "- Windows：`gift_ledger-stable-windows-v1.5.0-build1050099-setup.exe`\n"
            "- iOS：`gift_ledger-stable-ios-v1.5.0-build1050099-unsigned.ipa`\n"
            "- 设备架构对应的 versionCode 分别为 `1051099` 和 `1052099`。\n"
            "- SHA-256 校验值见 `releases/android/v1.5.0/SHA256SUMS.txt`。\n\n"
            "## ✅ 验证\n\n"
            "- 定向测试 31 项通过。\n"
        ),
        "BUILD.md": (
            "# 🔨 构建指南\n\n"
            "当前 stable 版本：`1.5.0+1050099`，Release tag：`v1.5.0`。\n\n"
            "```bash\n"
            "iscc ^\n"
            "  /DAppVersion=1.5.0 ^\n"
            "  /DAppBuild=1050099 ^\n"
            "  /DOutputBaseName=gift_ledger-stable-windows-v1.5.0-build1050099-setup ^\n"
            "  windows/installer/GiftLedger.iss\n"
            "```\n\n"
            "填写 `channel=stable`、`release_tag=v1.5.0`，产物为\n"
            "`gift_ledger-stable-ios-v1.5.0-build1050099-unsigned.ipa`。\n"
        ),
        "docs/BUILD_EN.md": (
            "# 🔨 Build Guide\n\n"
            "Current stable version: `1.5.0+1050099`; Release tag: `v1.5.0`.\n\n"
            "Set `channel=stable` and `release_tag=v1.5.0`.\n"
            "The artifact is `gift_ledger-stable-ios-v1.5.0-build1050099-unsigned.ipa`.\n"
        ),
        "docs/RELEASE_VERSION_RULES.md": (
            "# 发布版本填写规则\n\n"
            "待发布 stable 为 `1.5.1+1050199`，计划使用 GitHub Release tag `v1.5.1`。"
            "当前已公开版本为 `1.5.0+1050099`（`v1.5.0`）。\n"
        ),
    }


class PrepareReleaseTest(unittest.TestCase):
    def make_root(self, files: dict[str, str]) -> tempfile.TemporaryDirectory:
        tmp = tempfile.TemporaryDirectory(prefix="gift_ledger_release_")
        root = pathlib.Path(tmp.name)
        for relative, content in files.items():
            path = root / relative
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
        return tmp

    def read(self, root: pathlib.Path, relative: str) -> str:
        return (root / relative).read_text(encoding="utf-8")

    def test_finalizes_pending_release_and_generates_notes_from_commits(self) -> None:
        with self.make_root(fixture_files()) as tmp:
            root = pathlib.Path(tmp)
            changed = MODULE.prepare_release(
                root,
                version="1.5.1",
                release_date="2026-12-16",
                commit_subjects=FIXTURE_COMMITS,
            )

            self.assertIn("CHANGELOG.md", changed)
            self.assertIn("README.md", changed)
            self.assertIn("README_EN.md", changed)
            self.assertIn("RELEASE_NOTES.md", changed)
            self.assertIn("BUILD.md", changed)
            self.assertIn("docs/BUILD_EN.md", changed)

            self.assertIn(
                "# build number 规则：稳定版 1.5.1 -> 1050199；预发布版 1.5.1-beta.2 -> 1050102。",
                self.read(root, "pubspec.yaml"),
            )
            self.assertEqual(
                json.loads(self.read(root, "version.json")),
                {"version": "1.5.1"},
            )

            changelog = self.read(root, "CHANGELOG.md")
            self.assertIn("## [1.5.1] - 2026-12-16", changelog)
            self.assertNotIn("待发布", changelog)
            self.assertNotIn("旧的人工条目会被提交生成内容替换", changelog)
            self.assertNotIn("旧的人工修复条目", changelog)
            self.assertIn("### 新增与优化\n- ✨ 支持安全删除联系人。", changelog)
            self.assertIn(
                "### 修复\n- 🐛 安全存储初始化失败可重试。\n- 🐛 页面销毁后避免异步回调更新已卸载组件。",
                changelog,
            )
            self.assertNotIn("sync update manifest", changelog)
            self.assertNotIn("补充安全解锁回归测试", changelog)
            self.assertNotIn("自动提交信息统一", changelog)
            self.assertIn("### 验证\n- 定向测试 31 项通过。", changelog)
            self.assertIn(
                "版本升级为 `1.5.1+1050199`，稳定 Release tag 为 `v1.5.1`。",
                changelog,
            )
            self.assertLess(
                changelog.index("### 验证"),
                changelog.index("### 构建与发布"),
            )

            readme = self.read(root, "README.md")
            self.assertIn("**v1.5.1 (2026-12-16)**", readme)
            self.assertIn("- ✨ 支持安全删除联系人", readme)
            self.assertIn("- 🐛 安全存储初始化失败可重试", readme)
            self.assertNotIn("定向测试 31 项通过", readme)
            self.assertIn("**v1.5.0 (2026-12-14)**", readme)

            readme_en = self.read(root, "README_EN.md")
            self.assertIn("**v1.5.1 (2026-12-16)**", readme_en)
            self.assertIn("See the [full changelog](./CHANGELOG.md)", readme_en)
            self.assertIn("**v1.5.0 (2026-12-14)**", readme_en)

            notes = self.read(root, "RELEASE_NOTES.md")
            self.assertIn("# Release Notes - v1.5.1", notes)
            self.assertIn("## 🎉 随礼记 v1.5.1", notes)
            self.assertIn("2026-12-16 发布 · stable 通道 · Build 1050199", notes)
            self.assertNotIn("旧的手工发布说明", notes)
            self.assertIn("## ✨ 新增与优化", notes)
            self.assertIn("- ✨ 支持安全删除联系人。", notes)
            self.assertIn("## 🐛 修复", notes)
            self.assertIn("- 🐛 页面销毁后避免异步回调更新已卸载组件。", notes)
            self.assertNotIn("Android Release 包", notes)
            self.assertIn("## 📦 发布产物", notes)
            self.assertIn("## 💾 升级与安装", notes)
            self.assertIn("## ✅ 验证\n\n- 定向测试 31 项通过。", notes)
            self.assertIn(
                "gift_ledger-stable-android-v1.5.1-build1050199-armeabi-v7a.apk", notes
            )
            self.assertIn(
                "gift_ledger-stable-android-v1.5.1-build1050199-arm64-v8a.apk", notes
            )
            self.assertIn(
                "gift_ledger-stable-windows-v1.5.1-build1050199-setup.exe", notes
            )
            self.assertIn(
                "gift_ledger-stable-ios-v1.5.1-build1050199-unsigned.ipa", notes
            )

            build_md = self.read(root, "BUILD.md")
            self.assertIn("当前 stable 版本：`1.5.1+1050199`，Release tag：`v1.5.1`。", build_md)
            self.assertIn("/DAppVersion=1.5.1", build_md)
            self.assertIn("/DAppBuild=1050199", build_md)
            self.assertIn(
                "/DOutputBaseName=gift_ledger-stable-windows-v1.5.1-build1050199-setup",
                build_md,
            )
            self.assertIn("release_tag=v1.5.1", build_md)
            self.assertIn(
                "gift_ledger-stable-ios-v1.5.1-build1050199-unsigned.ipa", build_md
            )

            build_en = self.read(root, "docs/BUILD_EN.md")
            self.assertIn(
                "Current stable version: `1.5.1+1050199`; Release tag: `v1.5.1`.",
                build_en,
            )
            self.assertIn("release_tag=v1.5.1", build_en)
            self.assertIn(
                "gift_ledger-stable-ios-v1.5.1-build1050199-unsigned.ipa", build_en
            )

            rules = self.read(root, "docs/RELEASE_VERSION_RULES.md")
            self.assertIn(
                "待发布 stable 为 `1.5.1+1050199`，计划使用 GitHub Release tag `v1.5.1`。"
                "当前已公开版本为 `1.5.0+1050099`（`v1.5.0`）。",
                rules,
            )

            self.assertEqual(
                MODULE.prepare_release(
                    root,
                    version="1.5.1",
                    release_date="2026-12-16",
                    commit_subjects=FIXTURE_COMMITS,
                ),
                [],
            )

    def test_next_version_rolls_published_version_and_adds_generated_changelog(self) -> None:
        files = fixture_files()
        files["CHANGELOG.md"] = files["CHANGELOG.md"].replace(
            "## [1.5.1] - 待发布", "## [1.5.1] - 2026-12-16"
        )
        files["docs/RELEASE_VERSION_RULES.md"] = (
            "待发布 stable 为 `1.5.1+1050199`，计划使用 GitHub Release tag `v1.5.1`。"
            "当前已公开版本为 `1.5.0+1050099`（`v1.5.0`）。\n"
        )
        with self.make_root(files) as tmp:
            root = pathlib.Path(tmp)
            changed = MODULE.prepare_release(
                root,
                version="1.6.0",
                release_date="2027-01-02",
                commit_subjects=[
                    "✨ feat(statistics): 增加年度统计视图",
                    "🐛 fix(refresh): 修复吸附头部与刷新手势冲突",
                ],
            )
            self.assertIn("CHANGELOG.md", changed)
            self.assertIn("pubspec.yaml", changed)

            pubspec = self.read(root, "pubspec.yaml")
            self.assertIn("version: 1.6.0+1060099", pubspec)
            self.assertIn("预发布版 1.6.0-beta.2 -> 1060002", pubspec)

            changelog = self.read(root, "CHANGELOG.md")
            new_heading = changelog.index("## [1.6.0] - 2027-01-02")
            old_heading = changelog.index("## [1.5.1] - 2026-12-16")
            self.assertLess(new_heading, old_heading)
            self.assertIn("- ✨ 增加年度统计视图。", changelog)
            self.assertIn("- 🐛 修复吸附头部与刷新手势冲突。", changelog)
            self.assertIn(
                "版本升级为 `1.6.0+1060099`，稳定 Release tag 为 `v1.6.0`。", changelog
            )
            self.assertIn(
                "### 验证\n- 待补充本地回归测试与静态分析结果。", changelog
            )

            rules = self.read(root, "docs/RELEASE_VERSION_RULES.md")
            self.assertIn(
                "待发布 stable 为 `1.6.0+1060099`，计划使用 GitHub Release tag `v1.6.0`。"
                "当前已公开版本为 `1.5.1+1050199`（`v1.5.1`）。",
                rules,
            )

            readme = self.read(root, "README.md")
            self.assertIn("**v1.6.0 (2027-01-02)**", readme)
            self.assertIn("- ✨ 增加年度统计视图", readme)
            self.assertLess(
                readme.index("**v1.6.0 (2027-01-02)**"),
                readme.index("**v1.5.0 (2026-12-14)**"),
            )

            self.assertEqual(
                MODULE.prepare_release(
                    root,
                    version="1.6.0",
                    release_date="2027-01-02",
                    commit_subjects=[
                        "✨ feat(statistics): 增加年度统计视图",
                        "🐛 fix(refresh): 修复吸附头部与刷新手势冲突",
                    ],
                ),
                [],
            )

    def test_classifies_commits_and_ignores_maintenance_types(self) -> None:
        sections = MODULE.classify_commit_subjects(
            [
                "✨ feat(contacts): 支持安全删除联系人",
                "⚡ perf(ledger): 优化批量查询",
                "🐛 fix(security): 修复存储失败",
                "fix: 没有 emoji 的修复",
                "📝 docs(release): 文档提交",
                "chore: sync update manifest",
                "🧪 test(ledger): 测试提交",
                "refactor: 整理服务结构",
                "Update README",
                "✨ feat(contacts): 支持安全删除联系人",
            ]
        )
        self.assertEqual(
            sections[MODULE.CATEGORY_ADDED],
            [
                "- ✨ 支持安全删除联系人。",
                "- ⚡ 优化批量查询。",
                "- ♻️ 整理服务结构。",
            ],
        )
        self.assertEqual(
            sections[MODULE.CATEGORY_FIXED],
            [
                "- 🐛 修复存储失败。",
                "- 🐛 没有 emoji 的修复。",
            ],
        )
        self.assertEqual(
            sections[MODULE.CATEGORY_OTHER],
            ["- 📌 Update README。"],
        )

    def test_collects_commits_since_latest_release_tag_from_git(self) -> None:
        if shutil.which("git") is None:
            self.skipTest("git not available")
        with self.make_root(fixture_files()) as tmp:
            root = pathlib.Path(tmp)
            env = os.environ.copy()
            env.update(
                {
                    "GIT_AUTHOR_NAME": "Test",
                    "GIT_AUTHOR_EMAIL": "test@example.com",
                    "GIT_COMMITTER_NAME": "Test",
                    "GIT_COMMITTER_EMAIL": "test@example.com",
                }
            )

            def git(*args: str) -> None:
                subprocess.run(
                    ["git", "-C", str(root), *args],
                    check=True,
                    capture_output=True,
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    env=env,
                )

            git("init")
            git("config", "user.name", "Test")
            git("config", "user.email", "test@example.com")
            git("add", ".")
            git("commit", "-m", "📦 chore(release): 发布正式版本 1.5.0")
            git("tag", "v1.5.0")
            git("commit", "--allow-empty", "-m", "✨ feat(contacts): 支持安全删除联系人")

            MODULE.prepare_release(
                root,
                version="1.5.1",
                release_date="2026-12-16",
            )
            changelog = self.read(root, "CHANGELOG.md")
            self.assertIn("- ✨ 支持安全删除联系人。", changelog)
            self.assertNotIn("发布正式版本 1.5.0", changelog)

    def test_check_mode_reports_changes_without_writing(self) -> None:
        with self.make_root(fixture_files()) as tmp:
            root = pathlib.Path(tmp)
            before = self.read(root, "RELEASE_NOTES.md")
            changed = MODULE.prepare_release(
                root,
                version="1.5.1",
                release_date="2026-12-16",
                commit_subjects=FIXTURE_COMMITS,
                write=False,
            )
            self.assertIn("RELEASE_NOTES.md", changed)
            self.assertEqual(self.read(root, "RELEASE_NOTES.md"), before)

    def test_rejects_invalid_and_prerelease_versions(self) -> None:
        with self.make_root(fixture_files()) as tmp:
            root = pathlib.Path(tmp)
            with self.assertRaisesRegex(MODULE.ReleasePreparationError, "仅用于稳定版"):
                MODULE.prepare_release(
                    root, version="1.5.2-beta.1", release_date="2026-12-16"
                )
            with self.assertRaisesRegex(MODULE.ReleasePreparationError, "无效的版本号"):
                MODULE.prepare_release(
                    root, version="1.6", release_date="2026-12-16"
                )
            with self.assertRaisesRegex(MODULE.ReleasePreparationError, "YYYY-MM-DD"):
                MODULE.prepare_release(
                    root, version="1.5.1", release_date="2026/12/16"
                )

    def test_published_version_override(self) -> None:
        with self.make_root(fixture_files()) as tmp:
            root = pathlib.Path(tmp)
            MODULE.prepare_release(
                root,
                version="1.5.1",
                release_date="2026-12-16",
                published_version="1.5.0",
                commit_subjects=FIXTURE_COMMITS,
            )
            self.assertIn(
                "当前已公开版本为 `1.5.0+1050099`（`v1.5.0`）。",
                self.read(root, "docs/RELEASE_VERSION_RULES.md"),
            )

    def test_updates_release_rules_from_published_stable_format(self) -> None:
        files = fixture_files()
        files["pubspec.yaml"] = (
            "name: gift_ledger\n"
            "# build number 规则：稳定版 2.0.0 -> 2000099；预发布版 2.0.0-beta.2 -> 2000002。\n"
            "version: 2.0.0+2000099\n"
        )
        files["docs/RELEASE_VERSION_RULES.md"] = (
            "# 发布版本填写规则\n\n"
            "当前 stable 为 `2.0.0+2000099`，GitHub Release tag 为 `v2.0.0`，已于 2026-12-19 公开。"
            "上一稳定版本为 `1.5.3+1050399`（`v1.5.3`）。\n"
        )
        with self.make_root(files) as tmp:
            root = pathlib.Path(tmp)
            MODULE.prepare_release(
                root,
                version="2.0.1",
                release_date="2026-12-21",
                commit_subjects=["🐛 fix(update): 更新弹窗完整展示说明摘要并支持局部上下滑动"],
            )
            self.assertIn(
                "待发布 stable 为 `2.0.1+2000199`，计划使用 GitHub Release tag `v2.0.1`。"
                "当前已公开版本为 `2.0.0+2000099`（`v2.0.0`）。",
                self.read(root, "docs/RELEASE_VERSION_RULES.md"),
            )


if __name__ == "__main__":
    unittest.main()
