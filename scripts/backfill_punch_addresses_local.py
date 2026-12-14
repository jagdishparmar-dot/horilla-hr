#!/usr/bin/env python
"""
LOCAL ONLY — backfill punch addresses from stored lat/lng.

Not used in deployment. Run manually against a local DB for testing:

  venv\\Scripts\\python.exe scripts\\backfill_punch_addresses_local.py
  venv\\Scripts\\python.exe scripts\\backfill_punch_addresses_local.py --dry-run
  venv\\Scripts\\python.exe scripts\\backfill_punch_addresses_local.py --limit 20

Respects Nominatim's ~1 req/s guideline via a sleep between calls.
"""

from __future__ import annotations

import argparse
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "horilla.settings")

import django

django.setup()

from attendance.methods.reverse_geocode import reverse_geocode_address
from attendance.models import AttendanceActivity
from django.db.models import Q


def _rows(limit: int | None):
    qs = AttendanceActivity.objects.filter(
        Q(
            clock_in_latitude__isnull=False,
            clock_in_longitude__isnull=False,
        )
        | Q(
            clock_out_latitude__isnull=False,
            clock_out_longitude__isnull=False,
        )
    ).filter(
        Q(clock_in_address__isnull=True)
        | Q(clock_in_address="")
        | Q(clock_out_address__isnull=True)
        | Q(clock_out_address="")
    ).order_by("id")
    if limit is not None:
        qs = qs[:limit]
    return qs


def main() -> int:
    parser = argparse.ArgumentParser(
        description="LOCAL ONLY: backfill AttendanceActivity punch addresses"
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Print what would be updated without saving",
    )
    parser.add_argument(
        "--limit",
        type=int,
        default=None,
        help="Max activities to process (default: all candidates)",
    )
    parser.add_argument(
        "--sleep",
        type=float,
        default=1.1,
        help="Seconds between Nominatim calls (default: 1.1)",
    )
    args = parser.parse_args()

    updated = 0
    skipped = 0
    failed = 0

    for activity in _rows(args.limit):
        changed = False

        need_in = (
            activity.clock_in_latitude is not None
            and activity.clock_in_longitude is not None
            and not (activity.clock_in_address or "").strip()
        )
        need_out = (
            activity.clock_out_latitude is not None
            and activity.clock_out_longitude is not None
            and not (activity.clock_out_address or "").strip()
        )

        if not need_in and not need_out:
            skipped += 1
            continue

        if need_in:
            address = reverse_geocode_address(
                activity.clock_in_latitude, activity.clock_in_longitude
            )
            time.sleep(args.sleep)
            if address:
                print(f"#{activity.pk} check-in → {address}")
                activity.clock_in_address = address
                changed = True
            else:
                print(f"#{activity.pk} check-in → (no address)")
                failed += 1

        if need_out:
            address = reverse_geocode_address(
                activity.clock_out_latitude, activity.clock_out_longitude
            )
            time.sleep(args.sleep)
            if address:
                print(f"#{activity.pk} check-out → {address}")
                activity.clock_out_address = address
                changed = True
            else:
                print(f"#{activity.pk} check-out → (no address)")
                failed += 1

        if changed and not args.dry_run:
            activity.save(
                update_fields=["clock_in_address", "clock_out_address"]
            )
            updated += 1
        elif changed:
            updated += 1

    mode = "dry-run" if args.dry_run else "saved"
    print(
        f"Done ({mode}): updated={updated} skipped={skipped} failed_lookups={failed}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
