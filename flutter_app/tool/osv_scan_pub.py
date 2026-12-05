"""Scan pubspec.lock against OSV (Pub ecosystem). Exit 1 if any vulns found."""

from __future__ import annotations

import json
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / "pubspec.lock"


def hosted_packages(lock_text: str) -> list[tuple[str, str]]:
    packages: dict[str, str] = {}
    current: str | None = None
    version: str | None = None
    source: str | None = None
    for line in lock_text.splitlines():
        m = re.match(r"^  ([a-zA-Z0-9_]+):$", line)
        if m:
            if current and version and source == "hosted":
                packages[current] = version
            current = m.group(1)
            version = None
            source = None
            continue
        if current is None:
            continue
        if line.strip().startswith("version:"):
            version = line.split("version:", 1)[1].strip().strip('"')
        elif line.strip().startswith("source:"):
            source = line.split("source:", 1)[1].strip()
    if current and version and source == "hosted":
        packages[current] = version
    return sorted(packages.items())


def query_batch(batch: list[tuple[str, str]]) -> list[dict]:
    body = json.dumps(
        {
            "queries": [
                {"package": {"name": name, "ecosystem": "Pub"}, "version": ver}
                for name, ver in batch
            ]
        }
    ).encode()
    req = urllib.request.Request(
        "https://api.osv.dev/v1/querybatch",
        data=body,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=90) as resp:
        data = json.load(resp)
    return data.get("results", [])


def main() -> int:
    items = hosted_packages(LOCK.read_text(encoding="utf-8"))
    print(f"Scanning {len(items)} hosted Pub packages from pubspec.lock …")
    findings: list[tuple[str, str, str, str]] = []
    for i in range(0, len(items), 40):
        batch = items[i : i + 40]
        results = query_batch(batch)
        for (name, ver), result in zip(batch, results):
            for vuln in result.get("vulns") or []:
                findings.append(
                    (
                        name,
                        ver,
                        str(vuln.get("id", "?")),
                        str(vuln.get("summary", ""))[:160],
                    )
                )

    out = ROOT / "tool" / "osv_scan_report.json"
    out.write_text(
        json.dumps(
            {
                "scanned": len(items),
                "vuln_count": len(findings),
                "findings": [
                    {"package": n, "version": v, "id": i, "summary": s}
                    for n, v, i, s in findings
                ],
            },
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )

    if not findings:
        print("No known OSV vulnerabilities for locked Pub packages.")
        print(f"Report: {out}")
        return 0

    print(f"Found {len(findings)} OSV match(es):")
    for name, ver, vid, summary in findings:
        print(f"  {vid}  {name}@{ver}  {summary}")
    print(f"Report: {out}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
