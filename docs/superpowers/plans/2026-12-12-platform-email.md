# Platform-managed email Implementation Plan

> **For agentic workers:** implement task-by-task; mark done as you go.

**Goal:** Control-panel SMTP template + Seed email job; tenant mail list visible with create/edit/delete disabled when platform-managed.

## Files
- `control/models.py` — `PlatformEmailConfig`; `ProvisionJob.Kind.SEED_EMAIL`; audit action
- `control/migrations/0020_…` — model + kind choices
- `base/models.py` — `is_platform_managed` on `DynamicEmailConfiguration`
- `base/migrations/0026_…` — field
- `control/provisioning.py` — `enqueue_seed_email`, `seed_platform_email`, `_run_claimed` branch
- `control/forms.py` / `views.py` / `urls.py` / templates / nav
- `base/cbv/mail_server.py`, `mail_server_action.html`, `base/views.py` — lock mutate

## Tasks
1. Models + migrations
2. Seed job + apply into tenant DB
3. Control UI (settings + tenant Seed email button)
4. Tenant read-only lock (UI + 403)
5. Tests
