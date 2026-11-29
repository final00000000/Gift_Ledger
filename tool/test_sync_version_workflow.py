"""执行版本同步工作流内嵌的实际 Python，验证产物可解析且稳定。"""

import json
import pathlib
import subprocess
import sys
import tempfile
import textwrap
import unittest


WORKFLOW = pathlib.Path(__file__).resolve().parents[1] / '.github/workflows/sync-version.yml'


class SyncVersionWorkflowTest(unittest.TestCase):
    def test_embedded_script_writes_valid_stable_json(self):
        workflow = WORKFLOW.read_text(encoding='utf-8')
        script = textwrap.dedent(workflow.split("python - <<'PY'\n", 1)[1].split('\n          PY', 1)[0])
        with tempfile.TemporaryDirectory(prefix='gift_ledger_version_') as tmp:
            root = pathlib.Path(tmp)
            (root / 'pubspec.yaml').write_text('name: gift_ledger\nversion: 1.4.0+1040099\n', encoding='utf-8')
            result = subprocess.run([sys.executable, '-c', script], cwd=root,
                                    capture_output=True, text=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            output = (root / 'version.json').read_text(encoding='utf-8')
            self.assertEqual(json.loads(output), {'version': '1.4.0'})
            self.assertEqual(output, '{"version":"1.4.0"}\n')


if __name__ == '__main__':
    unittest.main()
