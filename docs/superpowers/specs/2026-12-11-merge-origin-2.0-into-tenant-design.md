# Merge `origin/2.0` into `feature/database-per-tenant` - Design

Date: 2026-12-11
Status: Approved plan, pending spec review

## Goal

Bring all upstream Horilla changes from `origin/2.0` (identical in content to `fork/2.0`) into
`feature/database-per-tenant` while keeping the multi-tenant control plane, ClockMe mobile API/app,
marketing site and theme intact.

## Decisions

- **Strategy:** a fresh merge (`git merge origin/2.0`) on a new branch cut from the tip of
  `feature/database-per-tenant`. Not a rebase, and not a re-application of our features onto `2.0`.
- **Geofencing source of truth:** upstream punch restrictions (`punch_restrictions`, `location_sites`,
  `ClockOutPolicy`). ClockMe's `WorkSite` / `enforceable_fence` are ported onto them via a data migration.
- **Branding:** upstream `WHITE_LABELLING = env.bool(...)` is kept, together with `PRODUCT_NAME = "ClockMe"`.
- **Upstream telemetry** in a multi-tenant SaaS: decide during Phase 2 (default: off).

## Context

- Merge base: `6c15617b8` (`[REL] Prepare 2.4.0`). Upstream adds about 215 commits and 738 files.
- Our branch adds about 673 files, mostly new directories (`flutter_app`, `control`, `marketing`, `horilla_theme`).
- Real overlap: `horilla_api`, `geofencing`, `attendance`, `base`, `payroll`, `employee`, `horilla/settings`.
- The previous trial merge produced 26 conflicted paths (see `2.0-merge-conflict-report.md`).
- Safety nets: `backup/feature-database-per-tenant-before-2.0` and `stash@{0}`.

## Phases

### Phase 0 - Reset

1. `git merge --abort` on `review/merge-origin-2.0`.
2. Delete the untracked trial migrations: `attendance/migrations/0016_merge_*`,
   `employee/migrations/0013_merge_*`, `geofencing/migrations/0003_merge_*`.
3. Fetch, then pin the exact `origin/2.0` commit. Check whether it moved past `df40aa190`
   (new `2.5.0` tag and `dev/v2.0` movement seen).
4. Create `merge/2.0-into-tenant` from `feature/database-per-tenant`.
5. Commit this spec on that branch.
6. Run the test suite on the branch tip to record the baseline.

### Phase 1 - Merge and resolve in tiers (one commit per tier)

| Tier | Scope | Resolution |
|---|---|---|
| 1 Config | `.gitignore`, `horilla/settings/base.py`, `requirements.txt`, Docker/CI | Combine both sides. Check new dependencies against the tenant Docker image. |
| 2 Geofencing / attendance | `geofencing/models.py`, `attendance/views/clock_in_out.py`, `attendance/methods/utils.py`, `attendance/cbv/attendances.py` | Take upstream. Add a WorkSite to location-sites data migration. |
| 3 API / mobile | `horilla_api` auth, attendance, mobile and leave serializers | Replace `enforceable_fence` with `punch_restrictions` and `location_sites`. Keep mobile helpers and add leave forecast. Verify with Flutter. |
| 4 Roster / shared | `base/cbv/roster.py`, `horillafilters.py`, `attendance_rule.html` | Take upstream, then re-apply our tweaks. |
| 5 Templates / LDAP | 9 dashboard templates, report print modal, `horilla_ldap` | Take upstream, then re-apply tenant/theme edits once. Accept upstream deletion of `employee/.../import_ldap_users.py`. |

### Phase 2 - Tenant-specific checks

- Make each app's migration graph have a single leaf. Write the WorkSite data migration.
- Run `migrate` on a fresh tenant DB and on an existing tenant DB.
- Verify control-plane tenant provisioning runs all new migrations.
- Review auto-merged high-risk files: `base/middleware.py`, `base/signals.py`, `base/views.py`,
  `horilla/urls.py`, login/index templates, `horilla_theme/`.
- Confirm the new apps (`surveys`, `additional_info`, `base/telemetry`) are registered under the
  tenant-aware settings.

### Phase 3 - Verification gate

- `make test-smoke`, the full test suite, and tenant isolation tests.
- ClockMe API tests and a Flutter smoke test (login, punch, work sites).
- Manual check on a real tenant: login, clock in/out, dashboards, branding.
- Only then fast-forward `feature/database-per-tenant` to the merge branch. Restore the stash if still needed.

### Phase 4 - Sync hygiene

- Add `docs/upstream-divergence.md` listing deliberate divergences from upstream, to speed up the next sync.

## Risks

| Risk | Mitigation |
|---|---|
| WorkSite to location-sites data loss on production tenants | Data migration with tests, run against a copy of real tenant data first |
| A bad migration breaks every tenant DB | Test on fresh and existing tenant DBs before merging back |
| Layout or branding regressions pass tests | Manual visual check of login, dashboards and sidebar |
| Upstream moves during the merge | Pin the commit in Phase 0 and merge newer upstream commits afterward |

## Out of scope

- New features, refactors unrelated to the merge, and Flutter app changes beyond API compatibility fixes.
