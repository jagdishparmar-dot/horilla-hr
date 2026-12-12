# Control Should-have Implementation Plan

> **For agentic workers:** Implement task-by-task. Steps use checkbox syntax.

**Goal:** Ship SH 1,2,3,4,6,7,11 on the thin control-plane slice.

**Architecture:** Control DB fields + helpers (`notify`, `tenant_public_url`, capacity view); tighten `staff_required` vs support; subscription confirm + delete checklist UX.

**Tech Stack:** Django control app, existing quote/billing/metering, Django email.

## Global Constraints
- Email notifications only; no Slack.
- `is_staff` = super; `is_support` = soft ops.
- No tenant-app enforcement, MFA, custom domains, payment provider.

---

### Task 1: Models + migration (SH1, SH2 dedup, SH7)
- [ ] Add Tenant notes/owner/tags; Operator.is_support; OperatorNotice
- [ ] Migration + tests for fields

### Task 2: Auth + support gates (SH7)
- [ ] Allow support login; staff_required for dangerous views
- [ ] Operator form checkbox; tests 403/200

### Task 3: Notes/tags UI + directory filter (SH1)
- [ ] Form + detail save; list filter/display

### Task 4: URL scheme (SH11)
- [ ] `tenant_public_url`; replace hardcoded http in templates/views

### Task 5: Notifications (SH2)
- [ ] notify_operators + hooks + scheduled trial/stale check

### Task 6: Plan change confirm (SH3)
- [ ] Confirm step on subscription; optional invoice

### Task 7: Capacity page (SH4)
- [ ] `/control/capacity/` + CSV + nav

### Task 8: Delete checklist (SH6)
- [ ] Checklist fields on delete form; gate in view

### Task 9: Tests pass
- [ ] `control.tests.test_should_have` (+ related) green
