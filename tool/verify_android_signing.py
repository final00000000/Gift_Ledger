"""验证发布 APK 的签名有效性和固定证书，防止不同环境悄悄换钥。"""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


def normalize_fingerprint(value):
    fingerprint = value.strip().replace(":", "").lower()
    if not re.fullmatch(r"[0-9a-f]{64}", fingerprint):
        raise ValueError("Certificate fingerprint must contain exactly 64 hex digits")
    return fingerprint


def check_certificate(output, expected):
    fingerprints = re.findall(
        r"^Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F:]+)$",
        output,
        re.MULTILINE,
    )
    if len(fingerprints) != 1 or normalize_fingerprint(fingerprints[0]) != expected:
        raise ValueError("APK signer does not match the fixed release certificate")


def find_apksigner():
    executable = shutil.which("apksigner")
    if executable:
        return executable
    sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    if not sdk:
        raise ValueError("Set ANDROID_HOME or pass --apksigner")
    suffix = ".bat" if os.name == "nt" else ""
    candidates = list(Path(sdk).glob(f"build-tools/*/apksigner{suffix}"))
    if not candidates:
        raise ValueError("apksigner was not found in Android SDK build-tools")
    return str(max(candidates, key=lambda p: tuple(int(n) for n in re.findall(r"\d+", p.parent.name))))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apks", nargs="+", type=Path)
    parser.add_argument("--apksigner")
    parser.add_argument(
        "--expected", type=Path,
        default=Path(__file__).resolve().parents[1] / "android/signing-certificate.sha256",
    )
    args = parser.parse_args()
    try:
        expected = normalize_fingerprint(args.expected.read_text(encoding="utf-8"))
        signer = args.apksigner or find_apksigner()
        for apk in args.apks:
            result = subprocess.run(
                [signer, "verify", "--print-certs", str(apk)],
                capture_output=True, text=True, timeout=60, check=False,
            )
            if result.returncode:
                raise ValueError(f"APK signature verification failed: {apk.name}")
            check_certificate(result.stdout, expected)
            print(f"Verified {apk.name}: SHA-256 {expected}")
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        print(str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
