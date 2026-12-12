# Team & Approvals Implementation Plan

> **For agentic workers:** Execute task-by-task. Steps use checkbox syntax.

**Goal:** Add manager Team today + Approvals under More in ClockMe, reusing mobile API/UI structure.

**Architecture:** Capabilities on AuthSession (persisted); TeamRepository + ApprovalsRepository via Dio; Navigator from More.

**Tech Stack:** Flutter, Riverpod 2, Dio, existing More widgets.

## Global Constraints

- No new bottom tab; managers only via More.
- Full mode APIs only (no CompatTeamApi).
- Match ClockMe styling (`MorePage`, `more_*` / home colors).

---

### Task 1: Capabilities + session restore

- [ ] Add `Capabilities` to `auth/models.dart`; parse from login JSON
- [ ] Persist/restore session snapshot in `TokenStorage`
- [ ] Save on login; restore on bootstrap; clear on logout

### Task 2: Team feature

- [ ] Port `team_models.dart` (+ unit test for `TeamToday.build`)
- [ ] `TeamRepository` from mobile `TeamApi`
- [ ] `TeamScreen` + providers

### Task 3: Approvals feature

- [ ] Port `approval_models.dart` (+ filter unit test)
- [ ] `ApprovalsRepository` decide/fetch
- [ ] Controller with undo snackbar window
- [ ] `ApprovalsScreen`

### Task 4: Wire More + verify

- [ ] My Team tile when `isManager`
- [ ] `dart analyze` on touched paths
