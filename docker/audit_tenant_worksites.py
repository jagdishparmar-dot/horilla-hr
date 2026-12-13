"""
Audit WorkSite / GeoLocation rows across every tenant database.

Run inside the web (or provisioner) container where Django and DATABASE_URL
point at the control database:

  python manage.py shell < docker/audit_tenant_worksites.py

Or:

  python docker/audit_tenant_worksites.py

Optional filters:

  TENANT_SLUG=demo python docker/audit_tenant_worksites.py
  python docker/audit_tenant_worksites.py --slug demo
  python docker/audit_tenant_worksites.py --csv /tmp/worksites.csv
"""

from __future__ import annotations

import csv
import os
import sys
from pathlib import Path


def _ensure_django():
    if "django.db" in sys.modules and hasattr(sys.modules.get("django"), "apps"):
        try:
            from django.apps import apps

            if apps.ready:
                return
        except Exception:
            pass
    # Standalone: same pattern as manage.py
    root = Path(__file__).resolve().parents[1]
    if str(root) not in sys.path:
        sys.path.insert(0, str(root))
    os.environ.setdefault("DJANGO_SETTINGS_MODULE", "horilla.settings")
    import django

    django.setup()


def _parse_args(argv: list[str]) -> tuple[str | None, str | None]:
    slug = os.environ.get("TENANT_SLUG") or None
    csv_path = os.environ.get("AUDIT_CSV") or None
    args = list(argv[1:])
    while args:
        arg = args.pop(0)
        if arg in ("--slug", "-s") and args:
            slug = args.pop(0)
        elif arg in ("--csv", "-o") and args:
            csv_path = args.pop(0)
        elif arg in ("-h", "--help"):
            print(__doc__)
            sys.exit(0)
        else:
            print(f"Unknown argument: {arg}", file=sys.stderr)
            sys.exit(2)
    return slug, csv_path


def _table_exists(cursor, name: str) -> bool:
    cursor.execute(
        """
        SELECT EXISTS (
          SELECT 1
          FROM information_schema.tables
          WHERE table_schema = 'public' AND table_name = %s
        )
        """,
        [name],
    )
    return bool(cursor.fetchone()[0])


def _fetch_rows(cursor, table: str) -> tuple[list[str], list[tuple]]:
    cursor.execute(
        f"""
        SELECT column_name
        FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = %s
        ORDER BY ordinal_position
        """,
        [table],
    )
    columns = [row[0] for row in cursor.fetchall()]
    if not columns:
        return [], []
    # Prefer a stable, readable projection when columns exist.
    preferred = [
        "id",
        "name",
        "latitude",
        "longitude",
        "radius_in_meters",
        "start",
        "is_active",
        "company_id_id",
    ]
    select_cols = [c for c in preferred if c in columns]
    if not select_cols:
        select_cols = columns
    col_sql = ", ".join(select_cols)
    order = "id" if "id" in columns else select_cols[0]
    cursor.execute(f"SELECT {col_sql} FROM {table} ORDER BY {order}")
    return select_cols, list(cursor.fetchall())


def _print_section(title: str) -> None:
    print()
    print("=" * 72)
    print(title)
    print("=" * 72)


def main() -> int:
    _ensure_django()
    slug_filter, csv_path = _parse_args(sys.argv)

    from django.db import connections

    from control.db import ensure_tenant_connection
    from control.models import Tenant

    tenants = Tenant.objects.all().order_by("slug")
    if slug_filter:
        tenants = tenants.filter(slug=slug_filter)
        if not tenants.exists():
            print(f"No tenant with slug={slug_filter!r}")
            return 1

    summary_rows: list[dict] = []
    detail_csv_rows: list[dict] = []

    _print_section(
        f"Tenant worksite / geolocation audit "
        f"({tenants.count()} tenant(s))"
    )

    for tenant in tenants:
        line = {
            "slug": tenant.slug,
            "status": tenant.status,
            "db_name": tenant.db_name or "",
            "worksite_count": "n/a",
            "geolocation_count": "n/a",
            "company_fence_count": "n/a",
            "error": "",
        }
        print()
        print(
            f"--- {tenant.slug}  status={tenant.status}  "
            f"db={tenant.db_name or '(unset)'} ---"
        )
        if not tenant.db_name:
            line["error"] = "no db_name"
            print("  skip: no db_name")
            summary_rows.append(line)
            continue

        try:
            alias = ensure_tenant_connection(tenant)
            conn = connections[alias]
            with conn.cursor() as cursor:
                has_ws = _table_exists(cursor, "geofencing_worksite")
                has_gl = _table_exists(cursor, "geofencing_geolocation")
                has_gf = _table_exists(cursor, "geofencing_geofencing")

                if has_ws:
                    cols, rows = _fetch_rows(cursor, "geofencing_worksite")
                    line["worksite_count"] = str(len(rows))
                    print(f"  geofencing_worksite: {len(rows)} row(s)")
                    if cols and rows:
                        print("   ", " | ".join(cols))
                        for row in rows:
                            print("   ", " | ".join("" if v is None else str(v) for v in row))
                            detail_csv_rows.append(
                                {
                                    "slug": tenant.slug,
                                    "table": "geofencing_worksite",
                                    **{cols[i]: row[i] for i in range(len(cols))},
                                }
                            )
                else:
                    line["worksite_count"] = "missing"
                    print("  geofencing_worksite: (table missing — already migrated?)")

                if has_gl:
                    cols, rows = _fetch_rows(cursor, "geofencing_geolocation")
                    line["geolocation_count"] = str(len(rows))
                    print(f"  geofencing_geolocation: {len(rows)} row(s)")
                    if cols and rows:
                        print("   ", " | ".join(cols))
                        for row in rows:
                            print("   ", " | ".join("" if v is None else str(v) for v in row))
                            detail_csv_rows.append(
                                {
                                    "slug": tenant.slug,
                                    "table": "geofencing_geolocation",
                                    **{cols[i]: row[i] for i in range(len(cols))},
                                }
                            )
                else:
                    line["geolocation_count"] = "missing"
                    print("  geofencing_geolocation: (table missing)")

                if has_gf:
                    cursor.execute(
                        """
                        SELECT id, company_id_id, latitude, longitude,
                               radius_in_meters, start
                        FROM geofencing_geofencing
                        ORDER BY id
                        """
                    )
                    fences = cursor.fetchall()
                    line["company_fence_count"] = str(len(fences))
                    print(f"  geofencing_geofencing: {len(fences)} row(s)")
                    for row in fences:
                        print(
                            "    id={0} company={1} lat={2} lon={3} "
                            "radius={4} start={5}".format(*row)
                        )
                        detail_csv_rows.append(
                            {
                                "slug": tenant.slug,
                                "table": "geofencing_geofencing",
                                "id": row[0],
                                "company_id_id": row[1],
                                "latitude": row[2],
                                "longitude": row[3],
                                "radius_in_meters": row[4],
                                "start": row[5],
                            }
                        )
                else:
                    line["company_fence_count"] = "missing"
                    print("  geofencing_geofencing: (table missing)")
        except Exception as exc:  # noqa: BLE001 — audit must continue
            line["error"] = str(exc)
            print(f"  ERROR: {exc}")
        summary_rows.append(line)

    _print_section("Summary")
    print(
        f"{'slug':<24} {'status':<12} {'worksite':<10} "
        f"{'geolocation':<12} {'fence':<8} error"
    )
    for row in summary_rows:
        print(
            f"{row['slug']:<24} {row['status']:<12} {row['worksite_count']:<10} "
            f"{row['geolocation_count']:<12} {row['company_fence_count']:<8} "
            f"{row['error']}"
        )

    if csv_path:
        fieldnames = [
            "slug",
            "table",
            "id",
            "name",
            "latitude",
            "longitude",
            "radius_in_meters",
            "start",
            "is_active",
            "company_id_id",
        ]
        path = Path(csv_path)
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("w", newline="", encoding="utf-8") as fh:
            writer = csv.DictWriter(fh, fieldnames=fieldnames, extrasaction="ignore")
            writer.writeheader()
            for row in detail_csv_rows:
                writer.writerow(row)
        print()
        print(f"Wrote {len(detail_csv_rows)} detail row(s) to {path}")

    print()
    print(
        "Tip: run once before migrate_tenants / redeploy, save the output, "
        "then run again after and compare worksite vs geolocation counts."
    )
    return 0


# Runs for both `python docker/audit_tenant_worksites.py` and
# `python manage.py shell < docker/audit_tenant_worksites.py`.
_EXIT_CODE = main()
if __name__ == "__main__":
    raise SystemExit(_EXIT_CODE)
