# Control Should-have enhancements (1, 2, 3, 4, 6, 7, 11)

## Decisions
- Notifications: **operator email only** (Django `send_mail` / configured backend).
- Roles: keep **`is_staff` = super**; add **`is_support`** for non-staff operators with soft ops.
- Approach: thin control-plane slice (no Slack, no CRM micro-service).

## Scope

### SH1 — Notes & tags
- On `Tenant`: `internal_notes` (TextField), `sales_owner` (CharField), `tags` (CharField, comma-normalized).
- Edit on tenant overview; directory filter by one tag; show owner/tags on list/detail.

### SH2 — Notification hooks (email)
- `notify_operators(event, subject, body, *, tenant=None)` → active operators.
- Events: create/provision failed, backup failed, trial ending ≤3 days, past_due mark, provisioner stale.
- Dedup via `OperatorNotice` (event + optional tenant + day).
- Failures logged; never break provisioner/job loops.

### SH3 — Plan change wizard
- Subscription POST: confirm step with quote (old vs new), optional “Issue invoice now”, then lock prices + optional invoice.
- Reuse existing quote/lock helpers.

### SH4 — Usage & capacity
- `/control/capacity/`: seats %, storage %, last usage snapshot; CSV export.
- Data from `Tenant` snapshots + `TenantUsageDay` peaks only (no punch/API volume).

### SH6 — Safer delete checklist
- Danger zone: show backup SLA + open invoices; required checkboxes (final backup / notified / suspend-first as applicable); then slug confirm.
- Purge remains staff-only with existing invoice clearance.

### SH7 — Support role
- `Operator.is_support` boolean.
- `staff_required` unchanged (purge, restore, catalog, operators, invoice issue/void/paid/past_due, platform email).
- Support: login + soft tenant ops (view, notes, suspend/resume, migrate/backup/seed, quotas); no purge/restore/catalog/operator admin.

### SH11 — HTTPS / URL scheme
- `tenant_public_url(host, path="/")` using `HORILLA_PUBLIC_HTTPS` / `SECURE_SSL_REDIRECT` / secure request; `http` for localhost.
- Replace hardcoded `http://` in control templates/views for open/signup links.

## Non-goals
Slack, MFA, custom domains, tenant-app quota enforcement, payment provider, retention auto-purge cron, punch/API charts.

## Tests
Notes/tags/support migration; notify dedup + outbox; subscription confirm + invoice; capacity + CSV; delete checklist; support 403 on staff actions; URL scheme https vs localhost.
