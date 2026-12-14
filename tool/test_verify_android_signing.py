"""签名检查器的拒绝路径回归，避免将错误证书当作可升级包。"""

import unittest

from verify_android_signing import check_certificate, normalize_fingerprint


class SigningVerificationTest(unittest.TestCase):
    def test_normalizes_keytool_fingerprint(self):
        self.assertEqual(normalize_fingerprint(":".join(["AB"] * 32)), "ab" * 32)

    def test_rejects_invalid_fingerprint(self):
        for value in ["", "ab" * 31, "gg" * 32]:
            with self.assertRaises(ValueError):
                normalize_fingerprint(value)

    def test_accepts_exact_certificate(self):
        expected = "ab" * 32
        check_certificate(f"Signer #1 certificate SHA-256 digest: {expected}\n", expected)

    def test_rejects_different_missing_or_multiple_signers(self):
        expected = "ab" * 32
        for output in [
            "",
            f"Signer #1 certificate SHA-256 digest: {'cd' * 32}\n",
            f"Signer #1 certificate SHA-256 digest: {expected}\n"
            f"Signer #2 certificate SHA-256 digest: {expected}\n",
        ]:
            with self.assertRaises(ValueError):
                check_certificate(output, expected)


if __name__ == "__main__":
    unittest.main()
