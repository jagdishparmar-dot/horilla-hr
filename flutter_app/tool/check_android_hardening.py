"""Static release-hardening checks for the ClockMe Flutter Android app.

Fails on critical source regressions. Does not read keystore contents.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parent
ANDROID = ROOT / "android"
APP = ANDROID / "app"

SECRET_GLOBS = ("*.jks", "*.keystore", "key.properties")
SECRET_MARKERS = (
    "-----BEGIN PRIVATE KEY-----",
    "-----BEGIN RSA PRIVATE KEY-----",
    "-----BEGIN EC PRIVATE KEY-----",
    "-----BEGIN OPENSSH PRIVATE KEY-----",
)


def fail(message: str) -> None:
    print(f"FAIL {message}")
    raise SystemExit(1)


def ok(message: str) -> None:
    print(f"PASS {message}")


def read(path: Path) -> str:
    if not path.is_file():
        fail(f"missing {path.relative_to(ROOT)}")
    return path.read_text(encoding="utf-8")


def tracked(path: Path) -> bool:
    rel = path.relative_to(REPO).as_posix()
    result = subprocess.run(
        ["git", "ls-files", "--error-unmatch", "--", rel],
        cwd=REPO,
        capture_output=True,
        text=True,
    )
    return result.returncode == 0


def main() -> None:
    manifest = read(APP / "src/main/AndroidManifest.xml")
    for needle in (
        'android:allowBackup="false"',
        'android:usesCleartextTraffic="false"',
        'android:fullBackupContent="@xml/backup_rules"',
        'android:dataExtractionRules="@xml/data_extraction_rules"',
        'android:networkSecurityConfig="@xml/network_security_config"',
    ):
        if needle not in manifest:
            fail(f"main manifest missing {needle}")
    if 'android:debuggable="true"' in manifest:
        fail("main manifest sets debuggable=true")
    ok("main manifest backup, cleartext, and debuggable policy")

    release_net = read(APP / "src/main/res/xml/network_security_config.xml")
    if 'cleartextTrafficPermitted="true"' in release_net:
        fail("release network security config permits cleartext")
    if 'cleartextTrafficPermitted="false"' not in release_net:
        fail("release network security config does not deny cleartext")
    if 'src="user"' in release_net:
        fail("release network security config trusts user CAs")
    ok("release network security config")

    debug_net = read(APP / "src/debug/res/xml/network_security_config.xml")
    if "src/debug" not in debug_net and 'cleartextTrafficPermitted="true"' not in debug_net:
        fail("debug network security config is unexpected")
    debug_manifest = read(APP / "src/debug/AndroidManifest.xml")
    if 'android:usesCleartextTraffic="true"' not in debug_manifest:
        fail("debug manifest no longer isolates cleartext to the debug source set")
    ok("cleartext remains limited to the debug source set")

    gradle = read(APP / "build.gradle.kts")
    for needle in (
        "isMinifyEnabled = true",
        "isShrinkResources = true",
        "isDebuggable = false",
        'getDefaultProguardFile("proguard-android-optimize.txt")',
    ):
        if needle not in gradle:
            fail(f"release gradle missing {needle}")
    if 'signingConfigs.getByName("debug")' in gradle:
        fail("release signing falls back to the debug keystore")
    ok("R8 and release signing configuration")

    rules = read(APP / "proguard-rules.pro")
    if "com.codefest.clockme.MainActivity" not in rules:
        fail("proguard rules do not keep MainActivity")
    ok("proguard rules present")

    for name in ("backup_rules.xml", "data_extraction_rules.xml"):
        text = read(APP / "src/main/res/xml" / name)
        if "<exclude" not in text:
            fail(f"{name} does not exclude backup domains")
    ok("backup and device-transfer rules")

    paths = read(APP / "src/main/res/xml/filepaths.xml")
    if "<root-path" in paths or "<external-path" in paths:
        fail("file provider paths expose root or shared storage")
    ok("file provider paths are app-private")

    gitignore = read(ANDROID / ".gitignore")
    for needle in ("key.properties", "*.jks", "*.keystore"):
        if needle not in gitignore:
            fail(f"android/.gitignore missing {needle}")
    ok("keystore ignore rules")

    for pattern in SECRET_GLOBS:
        for path in ROOT.rglob(pattern):
            if any(part in {".dart_tool", "build", ".gradle"} for part in path.parts):
                continue
            if tracked(path):
                fail(f"tracked secret file {path.relative_to(REPO).as_posix()}")
    ok("no tracked keystore or key.properties")

    scan_roots = [ROOT / "lib", ROOT / "android", ROOT / "assets"]
    for folder in scan_roots:
        if not folder.exists():
            continue
        for path in folder.rglob("*"):
            if not path.is_file():
                continue
            if path.suffix.lower() not in {".dart", ".kt", ".xml", ".kts", ".properties", ".json", ".txt", ".md"}:
                continue
            if path.name == "key.properties":
                continue
            text = path.read_text(encoding="utf-8", errors="ignore")
            for marker in SECRET_MARKERS:
                if marker in text:
                    fail(f"private key marker in {path.relative_to(ROOT).as_posix()}")
    ok("no private-key markers in source")

    defines = ROOT / "store" / "dart_defines.release.json"
    if defines.exists() and tracked(defines):
        fail("store/dart_defines.release.json is tracked")
    ok("release dart-defines file is not tracked")

    print("Android hardening checks passed.")


if __name__ == "__main__":
    main()
