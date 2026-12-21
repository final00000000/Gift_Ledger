#!/usr/bin/env python3
"""发布前统一同步版本号、更新日志、文档和产物命名。

用法示例：
    python tool/prepare_release.py --version 1.5.1 --date 2026-12-16
    python tool/prepare_release.py --version 1.6.0 --check
    python tool/prepare_release.py --version 1.6.0 --since v1.5.1

更新日志会根据上次发布 tag 之后、当前 HEAD 之前的 gitmoji 提交自动生成：
- feat / perf / refactor / style -> 新增与优化
- fix / revert -> 修复
- docs / ci / chore / test / build / release 不写入用户更新日志
- 无法识别类型的普通提交归入“其他变更”

releases/update-manifest.json 不在此脚本中改写，它由发布 tag 触发的
publish-updates.yml 在 Release 产物公开后自动生成并回写。
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import pathlib
import re
import subprocess
import sys
from typing import Callable

TOOL_DIR = pathlib.Path(__file__).resolve().parent
if str(TOOL_DIR) not in sys.path:
    sys.path.insert(0, str(TOOL_DIR))

import resolve_release_metadata as release_meta  # noqa: E402


CATEGORY_ADDED = "新增与优化"
CATEGORY_FIXED = "修复"
CATEGORY_OTHER = "其他变更"
CATEGORY_ORDER = (CATEGORY_ADDED, CATEGORY_FIXED, CATEGORY_OTHER)
CATEGORY_HEADING_EMOJI = {
    CATEGORY_ADDED: "✨ 新增与优化",
    CATEGORY_FIXED: "🐛 修复",
    CATEGORY_OTHER: "📌 其他变更",
}
GENERATED_CHANGELOG_SECTIONS = set(CATEGORY_ORDER) | {"构建与发布"}
IGNORED_COMMIT_TYPES = {"docs", "ci", "chore", "test", "build", "release"}
TYPE_CATEGORY = {
    "feat": CATEGORY_ADDED,
    "perf": CATEGORY_ADDED,
    "refactor": CATEGORY_ADDED,
    "style": CATEGORY_ADDED,
    "fix": CATEGORY_FIXED,
    "revert": CATEGORY_FIXED,
}
DEFAULT_TYPE_EMOJI = {
    "feat": "✨",
    "perf": "⚡",
    "refactor": "♻️",
    "style": "🎨",
    "fix": "🐛",
    "revert": "↩️",
}
COMMIT_SUBJECT_PATTERN = re.compile(
    r"^(?:(?P<emoji>\S+)\s+)?(?P<type>[A-Za-z]+)"
    r"(?:\((?P<scope>[^)]+)\))?!?:\s*(?P<desc>.+)$"
)
RELEASE_METADATA_PATTERN = re.compile(
    r"^(?:待发布|\d{4}-\d{2}-\d{2} 发布) · (?:stable|beta) 通道 · Build \d+$",
    re.M,
)


class ReleasePreparationError(ValueError):
    """准备发布文件时发现的业务错误。"""


def _normalize_stable_version(raw: str) -> str:
    version = raw.strip()
    if version.startswith("v"):
        version = version[1:]
    match = release_meta.SEMVER_PATTERN.fullmatch(version)
    if not match:
        raise ReleasePreparationError(f"无效的版本号：{raw}")
    if match.group("prerelease"):
        raise ReleasePreparationError(
            "prepare_release.py 仅用于稳定版发布；beta 版本不写入 pubspec，请使用发布工作流参数发布。"
        )
    return version


def _read_doc(root: pathlib.Path, relative_path: str) -> tuple[str, str]:
    path = root / relative_path
    if not path.is_file():
        raise ReleasePreparationError(f"缺少发布文件：{relative_path}")
    raw = path.read_bytes().decode("utf-8")
    newline = "\r\n" if "\r\n" in raw else "\n"
    return raw.replace("\r\n", "\n"), newline


def _require_substitution(
    text: str,
    pattern: str | re.Pattern[str],
    replacement: str | Callable[[re.Match[str]], str],
    *,
    description: str,
    flags: int = 0,
) -> str:
    updated, count = re.subn(pattern, replacement, text, count=1, flags=flags)
    if count != 1:
        raise ReleasePreparationError(f"未找到需要更新的内容：{description}")
    return updated


def parse_pubspec_version(text: str) -> tuple[str, str]:
    match = re.search(r"^version:\s*([^\s#]+)", text, re.M)
    if not match:
        raise ReleasePreparationError("pubspec.yaml 中缺少 version")
    semver, separator, build_number = match.group(1).partition("+")
    if not separator or not build_number.isdigit():
        raise ReleasePreparationError("pubspec.yaml 的 version 必须包含 build number")
    return semver, build_number


def _format_commit_bullet(subject: str) -> tuple[str, str] | None:
    stripped = subject.strip()
    if not stripped or stripped.lower().startswith("merge "):
        return None

    match = COMMIT_SUBJECT_PATTERN.fullmatch(stripped)
    if not match:
        desc = stripped.rstrip("。.") + "。"
        return CATEGORY_OTHER, f"- 📌 {desc}"

    commit_type = match.group("type").lower()
    if commit_type in IGNORED_COMMIT_TYPES:
        return None

    category = TYPE_CATEGORY.get(commit_type, CATEGORY_OTHER)
    emoji = match.group("emoji") or DEFAULT_TYPE_EMOJI.get(commit_type, "📌")
    desc = match.group("desc").strip().rstrip("。.") + "。"
    return category, f"- {emoji} {desc}"


def classify_commit_subjects(subjects: list[str]) -> dict[str, list[str]]:
    grouped: dict[str, list[str]] = {category: [] for category in CATEGORY_ORDER}
    seen: set[str] = set()
    for subject in subjects:
        result = _format_commit_bullet(subject)
        if result is None:
            continue
        category, bullet = result
        if bullet in seen:
            continue
        seen.add(bullet)
        grouped[category].append(bullet)
    return {category: bullets for category, bullets in grouped.items() if bullets}


def _run_git(root: pathlib.Path, args: list[str]) -> str:
    process = subprocess.run(
        ["git", "-C", str(root), *args],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if process.returncode != 0:
        raise ReleasePreparationError(
            f"git {' '.join(args)} 执行失败：{process.stderr.strip()}"
        )
    return process.stdout


def _collect_git_commit_subjects(
    root: pathlib.Path,
    *,
    target_version: str,
    since_ref: str | None,
) -> list[str]:
    try:
        if since_ref:
            base_ref = since_ref
        else:
            latest_tag = _run_git(
                root, ["describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD"]
            ).strip()
            base_ref = latest_tag
            if latest_tag == f"v{target_version}":
                base_ref = _run_git(
                    root,
                    [
                        "describe",
                        "--tags",
                        "--abbrev=0",
                        "--match",
                        "v*",
                        f"{latest_tag}^",
                    ],
                ).strip()
    except ReleasePreparationError as exc:
        raise ReleasePreparationError(
            "无法自动确定上次发布 tag；请通过 --since 指定起始标签或提交。"
        ) from exc

    output = _run_git(
        root,
        [
            "log",
            "--reverse",
            "--no-merges",
            "--pretty=format:%s",
            f"{base_ref}..HEAD",
        ],
    )
    return [line.strip() for line in output.splitlines() if line.strip()]


def _replace_asset_names(text: str, version: str, build_number: int) -> str:
    pattern = re.compile(
        r"gift_ledger-(?:stable|beta)-(?P<platform>android|windows|ios)-"
        r"v[0-9A-Za-z][0-9A-Za-z.+-]*?-build\d+"
        r"(?P<suffix>-(?:armeabi-v7a|arm64-v8a)\.apk|-setup(?:\.exe)?|-unsigned(?:\.ipa)?)"
    )

    def replace(match: re.Match[str]) -> str:
        platform = match.group("platform")
        suffix = match.group("suffix")
        return f"gift_ledger-stable-{platform}-v{version}-build{build_number}{suffix}"

    return pattern.sub(replace, text)


def _render_sections_markdown(
    sections: dict[str, list[str]],
    *,
    heading_level: int,
    emoji_headings: bool = False,
) -> str:
    prefix = "#" * heading_level
    blocks: list[str] = []
    for category in CATEGORY_ORDER:
        bullets = sections.get(category)
        if not bullets:
            continue
        title = (
            CATEGORY_HEADING_EMOJI[category] if emoji_headings else category
        )
        blocks.append(f"{prefix} {title}\n" + "\n".join(bullets))
    return "\n\n".join(blocks)


def _build_release_section(
    version: str,
    build_number: int,
    date: str,
    sections: dict[str, list[str]],
    *,
    verification_placeholder: bool,
) -> str:
    body_blocks: list[str] = []
    generated = _render_sections_markdown(sections, heading_level=3)
    if generated:
        body_blocks.append(generated)
    else:
        body_blocks.append("### 新增与优化\n- 待补充本次更新内容。")
    if verification_placeholder:
        body_blocks.append("### 验证\n- 待补充本地回归测试与静态分析结果。")
    body_blocks.append(
        "### 构建与发布\n"
        f"- 版本升级为 `{version}+{build_number}`，稳定 Release tag 为 `v{version}`。\n"
        "- Android 继续发布 ARMv7、ARM64 split APK，Windows 发布安装器，"
        "iOS 发布未签名 IPA；Web 不随 Release 提供 ZIP。"
    )
    return f"## [{version}] - {date}\n\n" + "\n\n".join(body_blocks) + "\n\n"


def _preserved_changelog_sections(
    section_text: str, *, keep_generated_sections: bool
) -> list[str]:
    headings = list(re.finditer(r"^### .*$", section_text, re.M))
    preserved: list[str] = []
    for index, heading in enumerate(headings):
        end = headings[index + 1].start() if index + 1 < len(headings) else len(section_text)
        block = section_text[heading.start() : end].strip()
        title = heading.group(0)[4:].strip()
        if title == "构建与发布":
            continue
        if not keep_generated_sections and title in GENERATED_CHANGELOG_SECTIONS:
            continue
        if block:
            preserved.append(block)
    return preserved


def _update_changelog(
    text: str,
    version: str,
    build_number: int,
    date: str,
    sections: dict[str, list[str]],
) -> str:
    heading = f"## [{version}] - {date}"
    existing = re.search(rf"^## \[{re.escape(version)}\] - .*$", text, re.M)

    if existing:
        section_end_match = re.search(r"^## \[", text[existing.end() :], re.M)
        section_end = (
            existing.end() + section_end_match.start()
            if section_end_match
            else len(text)
        )
        existing_body = text[existing.end() : section_end]
        preserved = _preserved_changelog_sections(
            existing_body, keep_generated_sections=not sections
        )
        has_verification = any(
            block.startswith("### 验证") for block in preserved
        )
        new_block = _build_release_section(
            version,
            build_number,
            date,
            sections,
            verification_placeholder=not has_verification,
        )
        body = new_block.strip().split("\n", 1)[1].strip()
        merged = f"{heading}\n\n{body}"
        if preserved:
            # 保留人工维护的验证等段落，放在自动生成内容之后、构建与发布之前。
            build_marker = "\n\n### 构建与发布"
            if build_marker in merged:
                before_build, after_build = merged.split(build_marker, 1)
                merged = (
                    before_build
                    + "\n\n"
                    + "\n\n".join(preserved)
                    + build_marker
                    + after_build
                )
        updated_section = merged + "\n\n"
        return text[: existing.start()] + updated_section + text[section_end:]

    new_block = _build_release_section(
        version,
        build_number,
        date,
        sections,
        verification_placeholder=True,
    )
    unreleased = re.search(r"^## \[未发布\].*?(?=^## \[|\Z)", text, re.M | re.S)
    if not unreleased:
        raise ReleasePreparationError("CHANGELOG.md 缺少 ## [未发布] 段落")
    before = text[: unreleased.end()].rstrip("\n") + "\n\n"
    after = text[unreleased.end() :].lstrip("\n")
    return before + new_block + after


def _extract_changelog_bullets(changelog_text: str, version: str) -> list[str]:
    heading = re.search(rf"^## \[{re.escape(version)}\] - .*$", changelog_text, re.M)
    if not heading:
        return []
    rest = changelog_text[heading.end() :]
    next_heading = re.search(r"^## \[", rest, re.M)
    section = rest[: next_heading.start()] if next_heading else rest

    allowed_heading = re.compile(r"新增|优化|修复|变更|改进|Added|Changed|Fixed", re.I)
    preferred: list[str] = []
    all_bullets: list[str] = []
    current_heading = ""
    for line in section.splitlines():
        stripped = line.strip()
        if stripped.startswith("### "):
            current_heading = stripped[4:].strip()
            continue
        if not stripped.startswith("- "):
            continue
        readme_bullet = stripped.rstrip("。")
        all_bullets.append(readme_bullet)
        if allowed_heading.search(current_heading):
            preferred.append(readme_bullet)
    return preferred or all_bullets


def _update_readme_changelog(
    text: str,
    *,
    marker: str,
    version: str,
    date: str,
    bullets: list[str],
    fallback_bullet: str,
) -> str:
    new_heading = f"**v{version} ({date})**"
    entry_lines = bullets or [fallback_bullet]
    entry_block = new_heading + "\n" + "\n".join(entry_lines) + "\n\n"

    target_heading = re.search(
        rf"^\*\*v{re.escape(version)} \([^)]*\)\*\*$", text, re.M
    )
    if target_heading:
        tail = text[target_heading.end() :]
        next_marker = re.search(r"^(?:\*\*v[0-9]|👉|\[)", tail, re.M)
        end = next_marker.start() if next_marker else len(tail)
        return text[: target_heading.start()] + entry_block + tail[end:].lstrip("\n")

    marker_index = text.find(marker)
    if marker_index == -1:
        raise ReleasePreparationError(f"README 中缺少更新日志标题：{marker}")
    insertion_index = marker_index + len(marker)
    rest = text[insertion_index:].lstrip("\n")
    return text[:insertion_index] + "\n\n" + entry_block + rest


def _extract_release_verification(text: str) -> str:
    match = re.search(
        r"^## ✅ 验证\s*$\n?(.*?)(?=^## |\Z)", text, re.M | re.S
    )
    if match:
        body = match.group(1).strip()
        if body:
            return body
    return "待补充本地回归测试、静态分析结果与完整跨平台发布构建验证。"


def _update_release_notes(
    text: str,
    version: str,
    build_number: int,
    date: str,
    sections: dict[str, list[str]],
) -> str:
    updated = _require_substitution(
        text,
        r"^# Release Notes - v.*$",
        f"# Release Notes - v{version}",
        description="RELEASE_NOTES.md 标题",
        flags=re.M,
    )
    updated = _require_substitution(
        updated,
        r"^## 🎉 随礼记 v.*$",
        f"## 🎉 随礼记 v{version}",
        description="RELEASE_NOTES.md 版本标题",
        flags=re.M,
    )
    metadata_match = RELEASE_METADATA_PATTERN.search(updated)
    if not metadata_match:
        raise ReleasePreparationError("未找到需要更新的内容：RELEASE_NOTES.md 发布信息行")
    metadata_line = f"{date} 发布 · stable 通道 · Build {build_number}"
    verification = _extract_release_verification(updated)
    updated = (
        updated[: metadata_match.start()]
        + metadata_line
        + updated[metadata_match.end() :]
    )

    generated = _render_sections_markdown(
        sections, heading_level=2, emoji_headings=True
    )
    if not generated:
        generated = "## ✨ 新增与优化\n\n- 待补充本次更新内容。"
    body_start = updated.index(metadata_line) + len(metadata_line)
    standard_tail = (
        "## 📦 发布产物\n\n"
        f"- Android ARMv7：`gift_ledger-stable-android-v{version}-build{build_number}-armeabi-v7a.apk`\n"
        f"- Android ARM64：`gift_ledger-stable-android-v{version}-build{build_number}-arm64-v8a.apk`\n"
        f"- Windows 安装器：`gift_ledger-stable-windows-v{version}-build{build_number}-setup.exe`\n"
        f"- iOS 未签名 IPA：`gift_ledger-stable-ios-v{version}-build{build_number}-unsigned.ipa`\n\n"
        "## 💾 升级与安装\n\n"
        "- 升级前导出完整 JSON 备份并保存到应用之外，已有凭证时确认备份包含图片。\n"
        "- Android `v1.4.1` 起使用固定发布签名，可覆盖升级。`1.4.0` 及更早版本使用调试签名，"
        "升级时需先完成备份，再卸载旧版并安装新包。\n"
        "- Windows 使用安装器安装或升级，支持应用内检查与下载安装。\n"
        "- iOS IPA 需自行签名后安装，Web 需要自行构建和部署。\n\n"
        "## ✅ 验证\n\n"
        f"{verification}\n"
    )
    replacement = (
        "\n\n" + generated + "\n\n" + standard_tail
    )
    updated = updated[:body_start] + replacement
    return updated

def _update_build_md(text: str, version: str, build_number: int) -> str:
    updated = _require_substitution(
        text,
        r"当前 stable 版本：`[^`]+`，Release tag：`[^`]+`。",
        f"当前 stable 版本：`{version}+{build_number}`，Release tag：`v{version}`。",
        description="BUILD.md 当前 stable 版本",
    )
    updated = re.sub(
        r"(/DAppVersion=)[^\s^]+",
        lambda match: f"{match.group(1)}{version}",
        updated,
    )
    updated = re.sub(
        r"(/DAppBuild=)\d+",
        lambda match: f"{match.group(1)}{build_number}",
        updated,
    )
    updated = _replace_asset_names(updated, version, build_number)
    updated = re.sub(
        r"release_tag=v[0-9A-Za-z][0-9A-Za-z.+-]*",
        f"release_tag=v{version}",
        updated,
    )
    return updated


def _update_build_en_md(text: str, version: str, build_number: int) -> str:
    updated = _require_substitution(
        text,
        r"Current stable version: `[^`]+`; Release tag: `[^`]+`\.",
        f"Current stable version: `{version}+{build_number}`; Release tag: `v{version}`.",
        description="docs/BUILD_EN.md current stable version",
    )
    updated = _replace_asset_names(updated, version, build_number)
    updated = re.sub(
        r"release_tag=v[0-9A-Za-z][0-9A-Za-z.+-]*",
        f"release_tag=v{version}",
        updated,
    )
    return updated


def _update_release_rules(
    text: str,
    version: str,
    build_number: int,
    published_version: str,
    published_build: str,
) -> str:
    return _require_substitution(
        text,
        r"^(?:待发布 stable 为 `[^`]+`，计划使用 GitHub Release tag `[^`]+`。"
        r"当前已公开版本为 `[^`]+`（`[^`]+`）。"
        r"|当前 stable 为 `[^`]+`，GitHub Release tag 为 `[^`]+`，[^。]*。"
        r"上一稳定版本为 `[^`]+`（`[^`]+`）。)$",
        f"待发布 stable 为 `{version}+{build_number}`，"
        f"计划使用 GitHub Release tag `v{version}`。"
        f"当前已公开版本为 `{published_version}+{published_build}`"
        f"（`v{published_version}`）。",
        description="docs/RELEASE_VERSION_RULES.md 版本说明",
        flags=re.M,
    )


def _resolve_published_version(
    root: pathlib.Path,
    *,
    old_semver: str,
    old_build: str,
    target_version: str,
    override: str | None,
) -> tuple[str, str]:
    if override:
        published_version = _normalize_stable_version(override)
        return published_version, str(release_meta.derive_build_number(published_version))

    if old_semver != target_version:
        return old_semver, old_build

    rules_text, _ = _read_doc(root, "docs/RELEASE_VERSION_RULES.md")
    match = re.search(
        r"当前已公开版本为 `([^`+]+)\+(\d+)`（`v[^`]+`）", rules_text
    )
    if match:
        return match.group(1), match.group(2)
    raise ReleasePreparationError(
        "无法从 docs/RELEASE_VERSION_RULES.md 读取当前已公开版本，请通过 --published-version 指定"
    )


def prepare_release(
    root: pathlib.Path,
    *,
    version: str,
    release_date: str,
    published_version: str | None = None,
    since_ref: str | None = None,
    commit_subjects: list[str] | None = None,
    write: bool = True,
) -> list[str]:
    if not root.is_dir():
        raise ReleasePreparationError(f"仓库根目录不存在：{root}")
    try:
        dt.date.fromisoformat(release_date)
    except ValueError as exc:
        raise ReleasePreparationError(
            f"日期格式必须为 YYYY-MM-DD：{release_date}"
        ) from exc

    target_version = _normalize_stable_version(version)
    build_number = release_meta.derive_build_number(target_version)

    pubspec_text, _ = _read_doc(root, "pubspec.yaml")
    old_semver, old_build = parse_pubspec_version(pubspec_text)
    published_ver, published_build = _resolve_published_version(
        root,
        old_semver=old_semver,
        old_build=old_build,
        target_version=target_version,
        override=published_version,
    )

    subjects = (
        commit_subjects
        if commit_subjects is not None
        else _collect_git_commit_subjects(
            root, target_version=target_version, since_ref=since_ref
        )
    )
    sections = classify_commit_subjects(subjects)

    changelog_text, _ = _read_doc(root, "CHANGELOG.md")
    updated_changelog = _update_changelog(
        changelog_text, target_version, build_number, release_date, sections
    )
    readme_bullets = _extract_changelog_bullets(updated_changelog, target_version)

    replacements: dict[str, str] = {
        "pubspec.yaml": _update_pubspec(pubspec_text, target_version, build_number),
        "version.json": json.dumps(
            {"version": target_version}, ensure_ascii=False, separators=(",", ":")
        )
        + "\n",
        "CHANGELOG.md": updated_changelog,
        "README.md": _update_readme_changelog(
            _read_doc(root, "README.md")[0],
            marker="## 📋 更新日志",
            version=target_version,
            date=release_date,
            bullets=readme_bullets,
            fallback_bullet="- 待补充本次更新内容。",
        ),
        "README_EN.md": _update_readme_changelog(
            _read_doc(root, "README_EN.md")[0],
            marker="## 📋 Changelog",
            version=target_version,
            date=release_date,
            bullets=[],
            fallback_bullet="- See the [full changelog](./CHANGELOG.md) for details.",
        ),
        "RELEASE_NOTES.md": _update_release_notes(
            _read_doc(root, "RELEASE_NOTES.md")[0],
            target_version,
            build_number,
            release_date,
            sections,
        ),
        "BUILD.md": _update_build_md(
            _read_doc(root, "BUILD.md")[0], target_version, build_number
        ),
        "docs/BUILD_EN.md": _update_build_en_md(
            _read_doc(root, "docs/BUILD_EN.md")[0], target_version, build_number
        ),
        "docs/RELEASE_VERSION_RULES.md": _update_release_rules(
            _read_doc(root, "docs/RELEASE_VERSION_RULES.md")[0],
            target_version,
            build_number,
            published_ver,
            published_build,
        ),
    }

    changed: list[str] = []
    for relative_path, updated in replacements.items():
        original, newline = _read_doc(root, relative_path)
        if updated == original:
            continue
        changed.append(relative_path)
        if write:
            (root / relative_path).write_bytes(
                updated.replace("\n", newline).encode("utf-8")
            )
    return changed


def _update_pubspec(text: str, version: str, build_number: int) -> str:
    beta_build = release_meta.derive_build_number(f"{version}-beta.2")
    updated = _require_substitution(
        text,
        r"^version:\s*[^\s#]+$",
        f"version: {version}+{build_number}",
        description="pubspec.yaml 的 version",
        flags=re.M,
    )
    comment = (
        f"# build number 规则：稳定版 {version} -> {build_number}；"
        f"预发布版 {version}-beta.2 -> {beta_build}。"
    )
    updated, count = re.subn(
        r"^# build number 规则：.*$", lambda _: comment, updated, count=1, flags=re.M
    )
    if count == 0:
        updated = updated.replace(
            f"version: {version}+{build_number}",
            f"{comment}\nversion: {version}+{build_number}",
            1,
        )
    return updated


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="发布前同步 Gift Ledger 所有需要更新的版本信息与更新日志"
    )
    parser.add_argument(
        "--version",
        required=True,
        help="目标稳定版本号，如 1.5.1 或 v1.5.1",
    )
    parser.add_argument(
        "--date",
        default=dt.date.today().isoformat(),
        help="发布日期 YYYY-MM-DD，默认今天",
    )
    parser.add_argument(
        "--published-version",
        default=None,
        help="可选，当前已公开版本号；默认从 pubspec/发布规则文档推断",
    )
    parser.add_argument(
        "--since",
        default=None,
        help="可选，更新日志起始标签或提交（如 v1.5.0）；默认自动取最近 v* tag",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="只检查是否有文件需要更新，不写入文件；有差异时退出码为 1",
    )
    parser.add_argument(
        "--root",
        default=str(pathlib.Path(__file__).resolve().parents[1]),
        help="仓库根目录，默认脚本所在仓库",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    root = pathlib.Path(args.root).resolve()
    try:
        changed = prepare_release(
            root,
            version=args.version,
            release_date=args.date,
            published_version=args.published_version,
            since_ref=args.since,
            write=not args.check,
        )
    except (ReleasePreparationError, ValueError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    version = _normalize_stable_version(args.version)
    if args.check:
        if changed:
            print("以下文件需要同步发布版本：")
            for path in changed:
                print(f"- {path}")
            return 1
        print(f"发布版本信息已同步：v{version}")
        return 0

    if changed:
        print("已更新以下文件：")
        for path in changed:
            print(f"- {path}")
    else:
        print(f"发布版本信息已是最新：v{version}")

    print()
    print("后续步骤：")
    print("1. 校对 README_EN.md 更新要点与各文档占位内容")
    print("2. 提交并推送 master")
    print(f"3. git tag v{version} && git push origin v{version}")
    print("4. 等待 publish-updates.yml 完成构建、公开 Release，并自动回写应用内更新清单")
    return 0


if __name__ == "__main__":
    sys.exit(main())
