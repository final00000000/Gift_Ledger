"""所有平台附件上传完成后再公开 Release，兼容不可变发布。"""

from __future__ import annotations

import argparse
import json
import pathlib
import subprocess

from resolve_release_metadata import (
    build_asset_names,
    derive_build_number,
    parse_pubspec,
    resolve_channel_and_release_tag,
)


def publish_release(release_tag: str, pubspec: pathlib.Path) -> None:
    app_name, pubspec_semver, _ = parse_pubspec(pubspec)
    semver, channel, release_tag = resolve_channel_and_release_tag(
        event_name='workflow_dispatch',
        input_channel='',
        input_release_tag=release_tag,
        ref_name='',
        pubspec_semver=pubspec_semver,
    )
    expected_assets = set()
    for platform in ('android', 'windows', 'ios'):
        names = build_asset_names(
            app_name=app_name,
            channel=channel,
            platform=platform,
            semver=semver,
            build_number=derive_build_number(semver),
        )
        expected_assets.add(names['asset_name'])
        if platform == 'android':
            expected_assets.add(names['asset_name_armeabi_v7a'])

    result = subprocess.run(
        ['gh', 'release', 'view', release_tag, '--json', 'assets,isDraft'],
        check=True, capture_output=True, text=True,
    )
    release = json.loads(result.stdout)
    uploaded_assets = {
        asset['name'] for asset in release['assets']
        if asset['state'] == 'uploaded' and asset['size'] > 0
    }
    missing = expected_assets - uploaded_assets
    if missing:
        raise ValueError(f'Release assets are incomplete: {", ".join(sorted(missing))}')
    if release['isDraft']:
        subprocess.run(
            ['gh', 'release', 'edit', release_tag, '--draft=false',
             f'--prerelease={str(channel == "beta").lower()}',
             f'--latest={str(channel == "stable").lower()}'],
            check=True,
        )
    print(f'{release_tag} published with all {len(expected_assets)} required assets')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('release_tag')
    parser.add_argument('--pubspec', type=pathlib.Path, default=pathlib.Path('pubspec.yaml'))
    args = parser.parse_args()
    publish_release(args.release_tag, args.pubspec)
