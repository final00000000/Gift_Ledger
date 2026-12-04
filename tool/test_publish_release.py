import json
import pathlib
import subprocess
import unittest
from unittest.mock import patch

from publish_release import publish_release


class PublishReleaseTest(unittest.TestCase):
    def setUp(self):
        self.assets = [
            {'name': f'gift_ledger-stable-{suffix}', 'state': 'uploaded', 'size': 100}
            for suffix in (
                'android-v1.4.3-build1040399-arm64-v8a.apk',
                'android-v1.4.3-build1040399-armeabi-v7a.apk',
                'windows-v1.4.3-build1040399-setup.exe',
                'ios-v1.4.3-build1040399-unsigned.ipa',
            )
        ]

    def run_publish(self, command, assets, draft=True):
        command.return_value = subprocess.CompletedProcess(
            [], 0, stdout=json.dumps({'assets': assets, 'isDraft': draft}),
        )
        with patch('publish_release.parse_pubspec', return_value=('gift_ledger', '1.4.3', '1040399')):
            publish_release('v1.4.3', pathlib.Path('pubspec.yaml'))

    @patch('publish_release.subprocess.run')
    def test_complete_draft_is_published(self, command):
        self.run_publish(command, self.assets)
        command.assert_called_with(
            ['gh', 'release', 'edit', 'v1.4.3', '--draft=false',
             '--prerelease=false', '--latest=true'], check=True,
        )

    @patch('publish_release.subprocess.run')
    def test_missing_any_platform_asset_prevents_publication(self, command):
        for index in range(len(self.assets)):
            with self.subTest(missing=self.assets[index]['name']):
                command.reset_mock()
                with self.assertRaisesRegex(ValueError, 'incomplete'):
                    self.run_publish(command, self.assets[:index] + self.assets[index + 1:])
                self.assertEqual(command.call_count, 1)

    @patch('publish_release.subprocess.run')
    def test_empty_or_unfinished_asset_prevents_publication(self, command):
        for change in ({'size': 0}, {'state': 'starter'}):
            with self.subTest(change=change):
                command.reset_mock()
                assets = [dict(asset) for asset in self.assets]
                assets[0].update(change)
                with self.assertRaisesRegex(ValueError, 'incomplete'):
                    self.run_publish(command, assets)
                self.assertEqual(command.call_count, 1)

    @patch('publish_release.subprocess.run')
    def test_completed_public_release_can_be_rechecked(self, command):
        self.run_publish(command, self.assets, draft=False)
        self.assertEqual(command.call_count, 1)


if __name__ == '__main__':
    unittest.main()
