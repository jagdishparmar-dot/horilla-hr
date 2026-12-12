"""Inspect a release APK or AAB for debuggable and cleartext flags.

Usage:
  python tool/verify_android_artifact.py path/to/app-release.aab

Does not print signing secrets. App bundles store a protobuf manifest, so
debuggable is checked by attribute presence (omitted when false) and the
packaged network security config is checked for cleartextTrafficPermitted.
"""

from __future__ import annotations

import sys
import zipfile
from pathlib import Path


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: verify_android_artifact.py <apk-or-aab>")
    artifact = Path(sys.argv[1]).resolve()
    if not artifact.is_file():
        raise SystemExit(f"artifact not found: {artifact}")

    with zipfile.ZipFile(artifact) as bundle:
        names = bundle.namelist()
        manifest_name = next(
            (
                name
                for name in (
                    "base/manifest/AndroidManifest.xml",
                    "AndroidManifest.xml",
                )
                if name in names
            ),
            None,
        )
        if manifest_name is None:
            raise SystemExit("artifact has no AndroidManifest.xml")
        manifest = bundle.read(manifest_name)
        network = _read_named(bundle, names, "network_security_config.xml")
        paths = _read_named(bundle, names, "filepaths.xml")

    problems: list[str] = []
    if b"debuggable" in manifest:
        problems.append("manifest contains a debuggable attribute")
    else:
        print("PASS debuggable attribute is absent")

    if network is None:
        problems.append("network security config is missing")
    elif b"cleartextTrafficPermitted" in network and b"true" in network and b"false" not in network:
        problems.append("network security config permits cleartext")
    elif network is not None and b"false" in network:
        print("PASS packaged network security config denies cleartext")
    else:
        problems.append("network security config does not deny cleartext")

    if paths is not None and (b"root-path" in paths or b"<external-path" in paths):
        problems.append("file provider paths expose root or shared storage")
    elif paths is not None:
        print("PASS file provider paths do not expose storage root")

    if b"READ_EXTERNAL_STORAGE" in manifest or b"READ_MEDIA_IMAGES" in manifest:
        problems.append("broad media permission is present")
    else:
        print("PASS broad media permissions are absent")

    if problems:
        for item in problems:
            print(f"FAIL {item}")
        raise SystemExit(1)
    print(f"Inspected {artifact.name}")


def _read_named(bundle: zipfile.ZipFile, names: list[str], suffix: str) -> bytes | None:
    match = next((name for name in names if name.endswith(suffix)), None)
    if match is None:
        return None
    return bundle.read(match)


if __name__ == "__main__":
    main()
